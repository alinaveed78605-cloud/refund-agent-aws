# ==============================================================================
# File       : agent_api.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : REST API of the refund agent. Customers start a request, answer
#              questions and send a photo; the shop owner approves or rejects.
# Tech Stack : Python 3.10, FastAPI, LangGraph, PostgreSQL, Amazon Bedrock
# Needs      : database filled by setup_database.py; OWNER_PASSWORD, PHOTO_BUCKET,
#              TOPIC_ARN and SITE_URL set; AWS credentials for Bedrock, S3 and SNS
# Run        : uvicorn agent_api:app --host 0.0.0.0 --port 8000
# ==============================================================================
import hmac
import os
import uuid
from contextlib import asynccontextmanager

import psycopg
from botocore.exceptions import BotoCoreError, ClientError
from fastapi import Depends, FastAPI, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse, Response
from langgraph.checkpoint.postgres import PostgresSaver
from langgraph.types import Command
from psycopg_pool import PoolTimeout
from pydantic import BaseModel, Field

import graph
import notify
import store

OWNER_PASSWORD = os.getenv("OWNER_PASSWORD", "")
MAX_PHOTO_BYTES = 5 * 1024 * 1024

PHOTO_TEXT = "This refund needs a photo of the item. Please upload one."
WAITING_TEXT = "Thank you. Your request is waiting for the shop owner's approval, usually within 1 working day."

agent = None


@asynccontextmanager
async def start(app):
    # connect to the database once, before the first request
    global agent
    store.open_pool()
    agent = graph.build(PostgresSaver(store.pool))
    print("[startup] database connected, agent ready")
    yield
    store.pool.close()


app = FastAPI(title="Refund Agent API", version="1.0", lifespan=start,
              description="Checks refund requests and asks the shop owner about the big ones.")


class NewRequest(BaseModel):
    email: str = Field(..., max_length=200, pattern=r"^\s*[^@\s]+@[^@\s]+\s*$", examples=["asha@example.com"])
    message: str = Field(..., min_length=1, max_length=500,
                         examples=["My mixer from order 1042 is broken, I want a refund"])


class Message(BaseModel):
    message: str = Field(..., min_length=1, max_length=500)


class OwnerAnswer(BaseModel):
    approved: bool
    note: str = Field("", max_length=300)


class RequestView(BaseModel):
    request_id: str
    status: str
    reply: str


@app.exception_handler(psycopg.OperationalError)
@app.exception_handler(PoolTimeout)
@app.exception_handler(ClientError)
@app.exception_handler(BotoCoreError)
def service_down(request, exc):
    # database or AWS trouble: say try again instead of showing a crash
    print(f"[error] {type(exc).__name__}: {exc}")
    return JSONResponse(status_code=503, content={"detail": "Something is not reachable, please try again shortly"})


def config(thread_id):
    # tells LangGraph which saved request we mean
    return {"configurable": {"thread_id": thread_id}}


def waiting_for(snapshot):
    # details, photo or owner if the graph has stopped for someone, else None
    return snapshot.interrupts[0].value if snapshot.interrupts else None


def load(thread_id):
    # the saved request, or 404
    snapshot = agent.get_state(config(thread_id))
    if not snapshot.values:
        raise HTTPException(404, "Request not found")
    return snapshot


def view(thread_id):
    # what the customer should see right now
    snapshot = load(thread_id)
    stop = waiting_for(snapshot)
    if stop is None:
        done = not snapshot.next
        status = {"approve": "approved", "refuse": "refused"}[snapshot.values["decision"]] if done else "working"
        reply = snapshot.values["reply"] if done else "Your request is being checked."
    else:
        status = f"needs_{stop['kind']}"
        reply = {"details": stop.get("question"), "photo": PHOTO_TEXT, "owner": WAITING_TEXT}[stop["kind"]]
    return RequestView(request_id=thread_id, status=status, reply=reply)


def carry_on(thread_id, kind, value):
    # hand the answer to the stopped graph and let it continue
    snapshot = load(thread_id)
    stop = waiting_for(snapshot)
    if stop and stop["kind"] == kind:
        agent.invoke(Command(resume=value), config(thread_id))
    elif stop is None and snapshot.next:
        # an earlier try broke off halfway, finish it from the last saved step
        agent.invoke(None, config(thread_id))
    else:
        raise HTTPException(409, "This request is not waiting for that")


def owner_only(x_owner_password: str = Header("")):
    # the owner's pages need the password; no password set means no access
    if not OWNER_PASSWORD or not hmac.compare_digest(x_owner_password.encode(), OWNER_PASSWORD.encode()):
        raise HTTPException(401, "Wrong password")


@app.get("/live")
def live():
    # the app itself is running, no database check
    return {"status": "ok"}


@app.get("/health")
def health():
    # the app and its database are both working
    return {"status": "ok", "rules": store.one("SELECT count(*) AS n FROM policy_chunks")["n"]}


@app.post("/requests", response_model=RequestView)
def new_request(req: NewRequest):
    # a customer asks for a refund
    thread_id = str(uuid.uuid4())
    agent.invoke({"thread_id": thread_id, "email": req.email.strip().lower(), "messages": [req.message]},
                 config(thread_id))
    return view(thread_id)


@app.get("/requests/{request_id}", response_model=RequestView)
def get_request(request_id: str):
    # where the request stands now
    return view(request_id)


@app.post("/requests/{request_id}/message", response_model=RequestView)
def add_message(request_id: str, msg: Message):
    # the customer answers a question
    carry_on(request_id, "details", msg.message)
    return view(request_id)


@app.post("/requests/{request_id}/photo", response_model=RequestView)
def add_photo(request_id: str, photo: UploadFile):
    # check first, so only useful photos reach the bucket
    stop = waiting_for(load(request_id))
    if not stop or stop["kind"] != "photo":
        raise HTTPException(409, "This request is not waiting for a photo")
    data = photo.file.read(MAX_PHOTO_BYTES + 1)
    if len(data) > MAX_PHOTO_BYTES:
        raise HTTPException(413, "The photo is too big, the limit is 5 MB")
    if notify.photo_type(data) is None:
        raise HTTPException(415, "Please send a JPG or PNG photo")
    carry_on(request_id, "photo", notify.save_photo(request_id, data))
    return view(request_id)


@app.get("/owner/refunds", dependencies=[Depends(owner_only)])
def owner_list():
    # refunds that wait for the shop owner
    return store.waiting_refunds()


@app.get("/owner/refunds/{refund_id}/photo", dependencies=[Depends(owner_only)])
def owner_photo(refund_id: int):
    # the customer's photo, only for the owner
    refund = store.get_refund(refund_id)
    if not refund or not refund["photo_key"]:
        raise HTTPException(404, "No photo")
    data, kind = notify.read_photo(refund["photo_key"])
    return Response(data, media_type=kind)


@app.post("/owner/refunds/{refund_id}/answer", dependencies=[Depends(owner_only)])
def owner_answer(refund_id: int, answer: OwnerAnswer):
    # approve or reject, then the agent finishes the request
    refund = store.get_refund(refund_id)
    if not refund:
        raise HTTPException(404, "Refund not found")
    if refund["status"] != "waiting":
        raise HTTPException(409, "This refund already has an answer")
    carry_on(refund["thread_id"], "owner", {"approved": answer.approved, "note": answer.note.strip()})
    return {"status": store.get_refund(refund_id)["status"]}
