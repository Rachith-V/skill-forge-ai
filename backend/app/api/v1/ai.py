from fastapi import APIRouter, Depends, status
from app.api.deps import get_current_user
from app.models.user import User
from app.schemas.ai import (
    RoadmapRequest,
    RoadmapResponse,
    ProjectRequest,
    ProjectResponse,
)
from app.services.ollama import OllamaService

router = APIRouter()
ollama_service = OllamaService()


@router.post(
    "/generate-roadmap",
    response_model=RoadmapResponse,
    status_code=status.HTTP_200_OK,
)
async def generate_learning_roadmap(
    payload: RoadmapRequest,
    current_user: User = Depends(get_current_user),
) -> RoadmapResponse:
    """Generate a learning roadmap based on topic and timeframe using a local LLM via Ollama."""
    return await ollama_service.generate_roadmap(payload)


@router.post(
    "/generate-project",
    response_model=ProjectResponse,
    status_code=status.HTTP_200_OK,
)
async def generate_project_scaffold(
    payload: ProjectRequest,
    current_user: User = Depends(get_current_user),
) -> ProjectResponse:
    """Generate a structured project suggestion matching the technologies specified."""
    return await ollama_service.generate_project(payload)
