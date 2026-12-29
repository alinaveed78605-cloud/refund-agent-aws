# ==============================================================================
# File       : api.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : One place for all calls from the web pages to the refund agent.
# Tech Stack : Python 3.10, httpx
# Needs      : refund agent reachable at API_URL
# Run        : imported by customer.py and owner.py
# ==============================================================================
import os

import httpx

# where the agent lives; set in the container, falls back to a local run
API_URL = os.getenv("API_URL", "http://localhost:8000")


class ApiError(Exception):
    # carries a message that can be shown to the visitor
    pass


def call(method, path, **kwargs):
    # one request to the agent; every failure becomes a readable message
    try:
        r = httpx.request(method, f"{API_URL}{path}", timeout=90, **kwargs)
    except httpx.HTTPError:
        raise ApiError("The service is not reachable right now. Please try again in a minute.")
    if r.status_code == 422:
        raise ApiError("Please check your email address and message.")
    if r.status_code >= 400:
        try:
            raise ApiError(r.json()["detail"])
        except (ValueError, KeyError):
            raise ApiError(f"Something went wrong (HTTP {r.status_code}). Please try again.")
    return r
