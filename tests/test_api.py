"""Fast local tests (no AWS account needed) — run with: pytest -q"""
import importlib
import json
import os
import sys

import boto3
import pytest
from moto import mock_aws

ROOT = os.path.dirname(os.path.dirname(__file__))


@pytest.fixture
def aws():
    os.environ.update(AWS_DEFAULT_REGION="eu-central-1", TABLE_NAME="sites",
                      AWS_ACCESS_KEY_ID="test", AWS_SECRET_ACCESS_KEY="test")
    with mock_aws():
        boto3.client("dynamodb").create_table(
            TableName="sites", BillingMode="PAY_PER_REQUEST",
            AttributeDefinitions=[{"AttributeName": "id", "AttributeType": "S"}],
            KeySchema=[{"AttributeName": "id", "KeyType": "HASH"}])
        yield


def load(name):
    sys.path.insert(0, os.path.join(ROOT, "src", name))
    try:
        sys.modules.pop("app", None)
        return importlib.import_module("app")
    finally:
        sys.path.pop(0)


def test_add_and_list_sites(aws):
    api = load("api")
    r = api.handler({"httpMethod": "POST", "resource": "/sites",
                     "body": json.dumps({"url": "https://example.com"})}, None)
    assert r["statusCode"] == 201
    r = api.handler({"httpMethod": "GET", "resource": "/sites"}, None)
    assert [s["url"] for s in json.loads(r["body"])["sites"]] == ["https://example.com"]


def test_rejects_bad_url(aws):
    api = load("api")
    r = api.handler({"httpMethod": "POST", "resource": "/sites", "body": '{"url": "ftp://x"}'}, None)
    assert r["statusCode"] == 400


def test_checker_publishes_event_when_site_goes_down(aws, monkeypatch):
    checker = load("checker")
    checker.TABLE.put_item(Item={"id": "a", "url": "https://down.invalid", "status": "UP"})
    sent = []
    monkeypatch.setattr(checker, "probe", lambda url: (False, 12, "URLError"))
    monkeypatch.setattr(checker, "publish", lambda t, s, d: sent.append(t))
    checker.handler({}, None)
    assert sent == ["SiteDown"]
    item = checker.TABLE.get_item(Key={"id": "a"})["Item"]
    assert item["status"] == "DOWN" and item["checks_total"] == 1 and item["checks_up"] == 0
