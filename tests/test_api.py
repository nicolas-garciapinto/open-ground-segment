"""Every endpoint of the API answers with data. Runs on the warehouse that OGS_DATA_DIR points to."""

import pytest
from fastapi.testclient import TestClient

from api.main import app

client = TestClient(app)

REQUESTS = {
    "/api/status": ["/api/status"],
    "/api/measurements": ["/api/measurements?days=30", "/api/measurements?norad={norad}"],
    "/api/fleet": ["/api/fleet"],
    "/api/elements/current": ["/api/elements/current"],
    "/api/dictionary/{schema}/{table}": [
        "/api/dictionary/gold_core/fct_orbit_observation",
        "/api/dictionary/gold_fleet_monitoring/fleet_status",
    ],
}


@pytest.mark.parametrize("url", [url for urls in REQUESTS.values() for url in urls])
def test_endpoint_answers_with_data(url: str) -> None:
    if "{norad}" in url:
        url = url.format(norad=client.get("/api/fleet").json()[0]["norad_cat_id"])
    response = client.get(url)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body
    if isinstance(body, dict):
        assert all(value is not None for value in body.values())


def test_every_endpoint_is_tested() -> None:
    assert set(app.openapi()["paths"]) == set(REQUESTS)


def test_every_satellite_has_current_elements() -> None:
    fleet = {satellite["norad_cat_id"] for satellite in client.get("/api/fleet").json()}
    elements = {element["NORAD_CAT_ID"] for element in client.get("/api/elements/current").json()}
    assert elements == fleet
