from fastapi import APIRouter, Request

router = APIRouter()


@router.get("/health")
def health(request: Request):
    """Liveness plus this process's identity, so two sidecars on one data folder are distinguishable."""
    return {"status": "ok", "instance_id": request.app.state.instance_id, "pid": request.app.state.pid}
