from datetime import datetime, timedelta
from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.user import User
from app.models.goal import Goal
from app.models.skill import Skill
from app.schemas.goal import GoalOut, GoalCreate, GoalProgressUpdate, RoadmapEnrollRequest

router = APIRouter()


@router.get("/", response_model=List[GoalOut])
async def read_user_goals(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> List[GoalOut]:
    """Retrieve all goals linked to the current user's learning path."""
    query = select(Goal).where(Goal.user_id == current_user.id).order_by(Goal.target_date)
    result = await db.execute(query)
    return list(result.scalars().all())


@router.post("/", response_model=GoalOut, status_code=status.HTTP_201_CREATED)
async def create_custom_goal(
    payload: GoalCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> GoalOut:
    """Create a new manual goal."""
    goal = Goal(
        title=payload.title,
        target_date=payload.target_date,
        user_id=current_user.id,
        skill_id=payload.skill_id,
        status="active",
        progress=0,
    )
    db.add(goal)
    await db.commit()
    await db.refresh(goal)
    return goal


@router.put("/update/{goal_id}", response_model=GoalOut)
async def update_goal_progress(
    goal_id: int,
    payload: GoalProgressUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> GoalOut:
    """Update progress percentage and completion status for a goal."""
    result = await db.execute(
        select(Goal).where(Goal.id == goal_id, Goal.user_id == current_user.id)
    )
    goal = result.scalars().first()
    if not goal:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Goal not found.",
        )

    goal.progress = payload.progress
    if payload.status:
        goal.status = payload.status
    elif payload.progress >= 100:
        goal.status = "completed"
    else:
        goal.status = "active"

    await db.commit()
    await db.refresh(goal)
    return goal


@router.post("/enroll", response_model=List[GoalOut], status_code=status.HTTP_201_CREATED)
async def enroll_in_roadmap(
    payload: RoadmapEnrollRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> List[GoalOut]:
    """Dynamically split and enroll an AI-generated learning roadmap into active user goals."""
    # Try to find a matching skill to link these goals to
    skill_result = await db.execute(
        select(Skill).where(Skill.name.ilike(f"%{payload.topic}%"))
    )
    skill = skill_result.scalars().first()
    skill_id = skill.id if skill else None

    created_goals = []
    base_date = datetime.utcnow()

    for idx, step_title in enumerate(payload.steps):
        target_days = (idx + 1) * payload.duration_days_per_step
        target_date = base_date + timedelta(days=target_days)

        goal = Goal(
            title=f"Roadmap ({payload.topic}): {step_title}",
            target_date=target_date,
            user_id=current_user.id,
            skill_id=skill_id,
            status="active",
            progress=0,
        )
        db.add(goal)
        created_goals.append(goal)

    await db.commit()
    
    # Refresh all created goals
    for g in created_goals:
        await db.refresh(g)

    return created_goals
