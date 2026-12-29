# ==============================================================================
# File       : Dockerfile
# Author     : Ali Naveed
# Date       : 2026-12-29
# UseCase    : Image for the web pages: customer chat and owner approval page.
# Tech Stack : Docker, Python 3.10 slim, Streamlit
# Needs      : the Python files and requirements.txt in this folder
# Run        : docker build -t agent-ui:1.0 .
# ==============================================================================
FROM python:3.10-slim

# print logs straight away instead of buffering them
ENV PYTHONUNBUFFERED=1

WORKDIR /app

# libraries first, so a code change doesn't reinstall them on every build
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY *.py ./

# don't run the app as root
RUN useradd --create-home appuser
USER appuser

EXPOSE 8501

# headless: no email prompt, no attempt to open a browser inside the container
CMD ["streamlit", "run", "app.py", \
     "--server.port=8501", "--server.address=0.0.0.0", \
     "--server.headless=true", "--server.maxUploadSize=5", \
     "--browser.gatherUsageStats=false", "--client.toolbarMode=minimal"]
