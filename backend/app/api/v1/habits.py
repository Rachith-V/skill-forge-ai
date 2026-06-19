from datetime import datetime, timedelta
from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.user import User
from app.models.habit import Habit
from app.schemas.habit import HabitOut, HabitCreate

router = APIRouter()


@router.get("/", response_model=List[HabitOut])
async def read_user_habits(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> List[HabitOut]:
    """Retrieve all habits tracked by the current user."""
    result = await db.execute(
        select(Habit).where(Habit.user_id == current_user.id)
    )
    return list(result.scalars().all())


@router.post("/", response_model=HabitOut, status_code=status.HTTP_201_CREATED)
async def create_new_habit(
    payload: HabitCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> HabitOut:
    """Register a new developer habit for tracking."""
    habit = Habit(
        name=payload.name,
        frequency=payload.frequency,
        streak=0,
        last_completed_at=None,
        user_id=current_user.id,
    )
    db.add(habit)
    await db.commit()
    await db.refresh(habit)
    return habit


@router.post("/check-in/{habit_id}", response_model=HabitOut)
async def check_in_habit(
    habit_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> HabitOut:
    """Log a daily completion for a habit, updating active streaks."""
    result = await db.execute(
        select(Habit).where(Habit.id == habit_id, Habit.user_id == current_user.id)
    )
    habit = result.scalars().first()
    if not habit:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Habit not found.",
        )

    now = datetime.utcnow()

    if habit.last_completed_at:
        # Check if they already checked in today (e.g., within the last 12 hours)
        elapsed = now - habit.last_completed_at
        if elapsed < timedelta(hours=12):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Already checked in for this habit today.",
            )
        
        # Check if the streak is maintained (completed within 36 hours)
        if elapsed < timedelta(hours=36):
            habit.streak += 1
        else:
            # Streak broken! Reset to 1
            habit.streak = 1
    else:
        # First check-in
        habit.streak = 1

    habit.last_completed_at = now
    await db.commit()
    await db.refresh(habit)
    return habit
