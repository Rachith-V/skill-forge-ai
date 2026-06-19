from datetime import datetime
from typing import Optional
from pydantic import BaseModel, ConfigDict


class SkillBase(BaseModel):
    name: str
    description: Optional[str] = None
    category: Optional[str] = None


class SkillCreate(SkillBase):
    pass


class SkillOut(SkillBase):
    id: int
    model_config = ConfigDict(from_attributes=True)


class UserSkillBase(BaseModel):
    skill_id: int
    proficiency: str = "beginner"


class UserSkillCreate(UserSkillBase):
    pass


class UserSkillUpdate(BaseModel):
    proficiency: str


class UserSkillOut(BaseModel):
    user_id: int
    skill_id: int
    proficiency: str
    acquired_at: datetime
    skill_name: str
    category: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)
