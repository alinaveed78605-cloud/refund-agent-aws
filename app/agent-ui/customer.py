# ==============================================================================
# File       : customer.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Customer page. The customer asks for a refund in a chat, adds a
#              photo when asked, and sees the decision here.
# Tech Stack : Python 3.10, Streamlit
# Needs      : api.py in the same folder
# Run        : opened by app.py
# ==============================================================================
import streamlit as st

from api import ApiError, call

chat = st.session_state.setdefault("chat", {"id": None, "status": None, "messages": []})


def add(role, text):
    # remember one chat bubble
    chat["messages"].append((role, text))


def update(method, path, **kwargs):
    # send something to the agent and show what it answers
    try:
        result = call(method, path, **kwargs).json()
        chat.update(id=result["request_id"], status=result["status"])
        add("assistant", result["reply"])
    except ApiError as e:
        add("assistant", str(e))


@st.fragment(run_every="10s")
def look_for_answer():
    # ask every 10 seconds if the shop owner has answered
    st.caption("This page updates by itself when the shop owner answers.")
    try:
        result = call("GET", f"/requests/{chat['id']}").json()
    except ApiError:
        return
    if result["status"] != chat["status"]:
        chat["status"] = result["status"]
        add("assistant", result["reply"])
        st.rerun()


with st.sidebar:
    if chat["id"]:
        # one request belongs to one customer, so the address can't change now
        email = st.session_state["last_email"]
        st.markdown(f"Request from **{email}**")
    else:
        email = st.text_input("Your email address", value=st.session_state.get("last_email", ""),
                              placeholder="asha@example.com").strip()
        st.session_state["last_email"] = email
    if st.button("Start a new request", use_container_width=True):
        del st.session_state["chat"]
        st.rerun()
    with st.expander("Sample orders to try"):
        st.markdown("**asha@example.com**: 1042 mixer, 1043 kettle  \n"
                    "**imran@example.com**: 1044 table fan, 1045 face cream  \n"
                    "**meena@example.com**: 1046 toaster, 1047 ceiling fan, 1048 rice cooker")

st.title("Ask for a refund")
st.caption("Tell us your order number and what is wrong with the item.")

for role, text in chat["messages"]:
    with st.chat_message(role):
        st.markdown(text)

if chat["status"] == "needs_photo":
    photo = st.file_uploader("Photo of the item (JPG or PNG, up to 5 MB)", type=["jpg", "jpeg", "png"])
    if photo and st.button("Send photo", type="primary"):
        add("user", "Photo sent")
        with st.spinner("Sending your photo..."):
            update("POST", f"/requests/{chat['id']}/photo", files={"photo": (photo.name, photo.getvalue(), photo.type)})
        st.rerun()

if chat["status"] in ("needs_owner", "working"):
    look_for_answer()

if chat["status"] == "approved":
    st.success("Refund approved")
if chat["status"] == "refused":
    st.error("Refund not approved")

if chat["status"] in (None, "needs_details"):
    text = st.chat_input("Type your message...", max_chars=500)
    if text and not email:
        st.warning("Please enter your email address on the left first.")
    elif text:
        add("user", text)
        with st.chat_message("user"):
            st.markdown(text)
        with st.spinner("Checking your order..."):
            if chat["id"]:
                update("POST", f"/requests/{chat['id']}/message", json={"message": text})
            else:
                update("POST", "/requests", json={"email": email, "message": text})
        st.rerun()
