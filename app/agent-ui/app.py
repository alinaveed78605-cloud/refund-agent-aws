# ==============================================================================
# File       : app.py
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Start file of the web pages. Puts the customer chat and the shop
#              owner's page behind one address.
# Tech Stack : Python 3.10, Streamlit
# Needs      : customer.py, owner.py and api.py in this folder
# Run        : streamlit run app.py
# ==============================================================================
import streamlit as st

st.set_page_config(page_title="Shop Refunds")

st.navigation([
    st.Page("customer.py", title="Ask for a refund", url_path="refund", default=True),
    st.Page("owner.py", title="Shop owner", url_path="owner"),
]).run()
