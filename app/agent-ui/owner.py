# ==============================================================================
# File       : owner.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Shop owner page. Shows every refund that waits for an answer with
#              the customer's photo, and lets the owner approve or reject it.
# Tech Stack : Python 3.10, Streamlit
# Needs      : api.py in the same folder; the owner's password
# Run        : opened by app.py
# ==============================================================================
import streamlit as st

from api import ApiError, call


def owner_call(method, path, **kwargs):
    # same call as everywhere, with the owner's password added
    return call(method, path, headers={"X-Owner-Password": st.session_state["owner_password"]}, **kwargs)


def sign_in():
    # ask for the password and keep it only if the agent accepts it
    st.title("Shop owner")
    with st.form("sign_in"):
        password = st.text_input("Password", type="password")
        if st.form_submit_button("Sign in"):
            st.session_state["owner_password"] = password
            try:
                owner_call("GET", "/owner/refunds")
                st.session_state["owner_ok"] = True
                st.rerun()
            except ApiError as e:
                st.error(str(e))


def send_answer(refund, approved):
    # pass the owner's answer on and remember what to show after the reload
    try:
        note = st.session_state.get(f"note_{refund['refund_id']}", "")
        result = owner_call("POST", f"/owner/refunds/{refund['refund_id']}/answer",
                            json={"approved": approved, "note": note}).json()
        st.session_state["owner_message"] = f"Order {refund['order_id']}: refund {result['status']}."
    except ApiError as e:
        st.session_state["owner_message"] = f"Order {refund['order_id']}: {e}"


def show(refund):
    # one waiting refund with everything needed to decide
    with st.container(border=True):
        left, right = st.columns([1, 1])
        with left:
            st.subheader(f"Order {refund['order_id']}: {refund['product']}")
            st.markdown(f"**Amount:** {refund['amount']:,.0f} rupees  \n"
                        f"**Customer:** {refund['customer']} ({refund['email']})  \n"
                        f"**Reason:** {refund['reason']}  \n"
                        f"**Delivered:** {refund['days_since_delivery']} days ago")
            # the agent's own reason, so the owner sees why it needs him
            st.caption(refund["why"])
        with right:
            try:
                st.image(owner_call("GET", f"/owner/refunds/{refund['refund_id']}/photo").content)
            except ApiError as e:
                st.warning(f"Photo not available: {e}")
        st.text_input("Note for the customer (optional)", key=f"note_{refund['refund_id']}", max_chars=300)
        yes, no = st.columns(2)
        yes.button("Approve", key=f"yes_{refund['refund_id']}", type="primary", use_container_width=True,
                   on_click=send_answer, args=(refund, True))
        no.button("Reject", key=f"no_{refund['refund_id']}", use_container_width=True,
                  on_click=send_answer, args=(refund, False))


def waiting_list():
    # all refunds that need an answer
    st.title("Refunds waiting for you")
    if message := st.session_state.pop("owner_message", None):
        st.info(message)
    try:
        refunds = owner_call("GET", "/owner/refunds").json()
    except ApiError as e:
        st.error(str(e))
        return
    if not refunds:
        st.write("Nothing is waiting right now.")
    for refund in refunds:
        show(refund)
    if st.button("Refresh"):
        st.rerun()


if st.session_state.get("owner_ok"):
    waiting_list()
else:
    sign_in()
