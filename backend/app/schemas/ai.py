from typing import List, Optional
from pydantic import BaseModel, Field


# Inputs
class RoadmapRequest(BaseModel):
    topic: str = Field(..., description="The topic to generate a roadmap for, e.g. 'Docker' or 'GraphQL'.")
    current_level: str = Field("beginner", description="The current proficiency level: beginner, intermediate, advanced.")
    days_allocated: int = Field(30, description="Number of days allocated to learn this topic.")


class ProjectRequest(BaseModel):
    topic: str = Field(..., description="The main technology or concept, e.g. 'FastAPI and Flutter'.")
    difficulty: str = Field("intermediate", description="Project difficulty level: beginner, intermediate, advanced.")


# Outputs from AI
class RoadmapStep(BaseModel):
    step_number: int
    title: str
    description: str
    recommended_resources: List[str] = Field(default_factory=list)
    duration_days: int


class RoadmapResponse(BaseModel):
    topic: str
    estimated_total_hours: int
    target_audience: str
    steps: List[RoadmapStep]


class ProjectMilestone(BaseModel):
    phase: str
    tasks: List[str]


class ProjectResponse(BaseModel):
    title: str
    description: str
    tech_stack: List[str]
    estimated_difficulty: str
    milestones: List[ProjectMilestone]
