# ==============================================================================
# File       : Dockerfile
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Image for the refund agent API. The loader container starts from
#              the same image and runs setup_database.py to fill the database.
# Tech Stack : Docker, Python 3.10 slim, FastAPI, LangGraph
# Needs      : the Python files, sql folder, shop_policy.txt and
#              requirements.txt in this folder
# Run        : docker build -t agent-api:1.0 .
# ==============================================================================
FROM python:3.10-slim

# print logs straight away instead of buffering them
ENV PYTHONUNBUFFERED=1

WORKDIR /app

# libraries first, so a code change doesn't reinstall them on every build
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY *.py shop_policy.txt ./
COPY sql ./sql

# don't run the app as root
RUN useradd --create-home appuser
USER appuser

EXPOSE 8000
CMD ["uvicorn", "agent_api:app", "--host", "0.0.0.0", "--port", "8000"]
