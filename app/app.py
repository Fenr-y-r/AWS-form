import json
import os
import uuid
from datetime import datetime, timezone
from dotenv import load_dotenv
import boto3
from flask import Flask, render_template, request

load_dotenv()
app = Flask(__name__)

S3_BUCKET = os.environ["S3_BUCKET_NAME"]
AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")
s3 = boto3.client("s3", region_name=AWS_REGION)


@app.route("/", methods=["GET"])
def index():
    return render_template("index.html")


@app.route("/submit", methods=["POST"])
def submit():
    now = datetime.now(timezone.utc)
    payload = {
        "name": request.form.get("name", "").strip(),
        "message": request.form.get("message", "").strip(),
        "submitted_at": now.isoformat(),
    }
    object_key = f"submissions/{now.strftime('%Y%m%dT%H%M%SZ')}-{uuid.uuid4().hex[:8]}.json"

    s3.put_object(
        Bucket=S3_BUCKET,
        Key=object_key,
        Body=json.dumps(payload, indent=2),
        ContentType="application/json",
    )
    return render_template("index.html", key=object_key)


@app.route("/health", methods=["GET"])
def health():
    return {"status": "ok"}, 200