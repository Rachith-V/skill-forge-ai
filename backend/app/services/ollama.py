import json
import logging
import httpx
from fastapi import HTTPException, status
from pydantic import ValidationError

from app.core.config import settings
from app.schemas.ai import (
    RoadmapRequest,
    RoadmapResponse,
    ProjectRequest,
    ProjectResponse,
)

logger = logging.getLogger(__name__)


class OllamaService:
    """Async service to interface with local Ollama instance for roadmap and project generation."""

    def __init__(self, base_url: str = settings.OLLAMA_BASE_URL, model: str = settings.OLLAMA_MODEL):
        self.base_url = base_url.rstrip("/")
        self.model = model
        self.generate_endpoint = f"{self.base_url}/api/generate"

    async def _call_ollama(self, prompt: str) -> dict:
        """Helper to send POST request to Ollama's /api/generate endpoint with format=json."""
        payload = {
            "model": self.model,
            "prompt": prompt,
            "format": "json",
            "stream": False,
            "options": {
                "temperature": 0.3,  # Lower temperature for more structured, deterministic outputs
            }
        }
        
        async with httpx.AsyncClient(timeout=60.0) as client:
            try:
                response = await client.post(self.generate_endpoint, json=payload)
                response.raise_for_status()
                
                response_json = response.json()
                response_text = response_json.get("response", "")
                
                if not response_text:
                    raise HTTPException(
                        status_code=status.HTTP_502_BAD_GATEWAY,
                        detail="Received empty response from local Ollama instance."
                    )
                
                # Parse the inner string response which Ollama outputs as a JSON-encoded string
                return json.loads(response_text)
                
            except httpx.ConnectError:
                logger.error("Could not connect to Ollama at %s. Ensure Ollama is running.", self.base_url)
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail=f"Ollama service is not running at local endpoint ({self.base_url})."
                )
            except httpx.HTTPStatusError as e:
                logger.error("Ollama returned HTTP error: %s", e.response.text)
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail=f"Ollama returned error: {e.response.status_code}"
                )
            except json.JSONDecodeError as e:
                logger.error("Failed to decode JSON from Ollama output: %s", e)
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail="Local AI generated invalid JSON format."
                )

    async def generate_roadmap(self, request: RoadmapRequest) -> RoadmapResponse:
        """Generate a structured learning roadmap for a developer."""
        prompt_template = f"""
You are a highly experienced developer and learning architect.
Generate a structured learning roadmap for the topic: "{request.topic}".
Current experience level: {request.current_level}.
Total timeframe: {request.days_allocated} days.

You must respond with a JSON object that adheres strictly to the following schema:
{{
  "topic": "{request.topic}",
  "estimated_total_hours": 40,
  "target_audience": "description of target developer",
  "steps": [
    {{
      "step_number": 1,
      "title": "Introduction to concepts",
      "description": "Deep dive explanation of the fundamentals",
      "recommended_resources": ["Official Documentation Link", "Specific Tutorial Name"],
      "duration_days": 5
    }}
  ]
}}

Ensure the steps partition the total timeframe of {request.days_allocated} days cleanly.
Return ONLY the raw JSON object conforming to this schema. Do not output conversational text or markdown code blocks.
"""
        
        raw_json = await self._call_ollama(prompt_template)
        
        try:
            return RoadmapResponse(**raw_json)
        except ValidationError as e:
            logger.error("Validation error for generated Roadmap: %s", e)
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Local AI response did not validate against Roadmap schema: {str(e)}"
            )

    async def generate_project(self, request: ProjectRequest) -> ProjectResponse:
        """Generate a structured coding project outline for portfolio building and skill acquisition."""
        prompt_template = f"""
You are a senior technical lead.
Create a portfolio-worthy project description based on the technologies/topics: "{request.topic}".
Target difficulty level: {request.difficulty}.

You must respond with a JSON object that adheres strictly to the following schema:
{{
  "title": "A descriptive project title",
  "description": "A high-level project description highlighting what developers will build and why",
  "tech_stack": ["React", "FastAPI", "PostgreSQL"],
  "estimated_difficulty": "{request.difficulty}",
  "milestones": [
    {{
      "phase": "Phase 1: Setup and Architecture",
      "tasks": [
        "Initialize backend repository and configure database settings",
        "Set up basic router endpoints"
      ]
    }}
  ]
}}

Provide clear, actionable developer-centric tasks inside the milestones.
Return ONLY the raw JSON object conforming to this schema. Do not output conversational text or markdown code blocks.
"""

        raw_json = await self._call_ollama(prompt_template)
        
        try:
            return ProjectResponse(**raw_json)
        except ValidationError as e:
            logger.error("Validation error for generated Project: %s", e)
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Local AI response did not validate against Project schema: {str(e)}"
            )
