from datetime import datetime
from typing import Optional
from pydantic import BaseModel, ConfigDict


class HabitBase(BaseModel):
    name: str
    frequency: str = "daily"


class HabitCreate(HabitBase):
    pass


class HabitOut(HabitBase):
    id: int
    streak: int
    last_completed_at: Optional[datetime] = None
    user_id: int

    model_config = ConfigDict(from_attributes=True)
