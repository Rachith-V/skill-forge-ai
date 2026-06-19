from datetime import datetime
from typing import Optional, List
from pydantic import BaseModel, ConfigDict


class GoalBase(BaseModel):
    title: str
    target_date: datetime
    status: str = "active"
    progress: int = 0
    skill_id: Optional[int] = None


class GoalCreate(BaseModel):
    title: str
    target_date: datetime
    skill_id: Optional[int] = None


class GoalOut(GoalBase):
    id: int
    user_id: int
    model_config = ConfigDict(from_attributes=True)


class GoalProgressUpdate(BaseModel):
    progress: int  # 0 to 100
    status: Optional[str] = None


# For enrolling an entire AI generated roadmap
class RoadmapEnrollRequest(BaseModel):
    topic: str
    steps: List[str]  # Step titles to turn into goals
    duration_days_per_step: int = 5
