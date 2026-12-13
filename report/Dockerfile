# ---- What is an image? A frozen filesystem + metadata (entrypoint, env, user). ----
# Every instruction below adds a read-only LAYER. Layers are cached and shared,
# so put the things that change least at the top.

# 1. Base layer: a minimal Debian + Python. "slim" ≈ 50MB vs ~400MB for the full image.
FROM python:3.12-slim

# 2. Don't run as root inside the container.
RUN useradd --create-home app
WORKDIR /home/app

# 3. Dependencies first — this layer is reused as long as requirements.txt doesn't change.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 4. Application code last — it changes most often.
COPY report.py .

USER app
# 5. What runs when the container starts. Same command on a laptop, Fargate, EKS or EC2.
ENTRYPOINT ["python", "report.py"]
