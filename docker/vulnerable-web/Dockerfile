FROM python:3.11-slim
WORKDIR /app
RUN pip install --no-cache-dir flask
COPY app.py .
EXPOSE 5000
# Intentionally running as root (no USER directive) - part of the lab
CMD ["python", "app.py"]
