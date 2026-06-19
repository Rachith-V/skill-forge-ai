from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.user import User
from app.models.skill import Skill, UserSkill
from app.schemas.skill import UserSkillOut, UserSkillCreate, UserSkillUpdate

router = APIRouter()


@router.get("/", response_model=List[UserSkillOut])
async def read_user_skills(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> List[UserSkillOut]:
    """Retrieve all skills linked to the current user's profile."""
    result = await db.execute(
        select(UserSkill).where(UserSkill.user_id == current_user.id)
    )
    user_skills = result.scalars().all()
    
    out_list = []
    for us in user_skills:
        skill_result = await db.execute(
            select(Skill).where(Skill.id == us.skill_id)
        )
        skill = skill_result.scalars().first()
        if skill:
            out_list.append(
                UserSkillOut(
                    user_id=us.user_id,
                    skill_id=us.skill_id,
                    proficiency=us.proficiency,
                    acquired_at=us.acquired_at,
                    skill_name=skill.name,
                    category=skill.category,
                )
            )
    return out_list


@router.post("/add", response_model=UserSkillOut)
async def add_user_skill(
    payload: UserSkillCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> UserSkillOut:
    """Link a skill from the directory to the user's profile."""
    result = await db.execute(
        select(Skill).where(Skill.id == payload.skill_id)
    )
    skill = result.scalars().first()
    if not skill:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Skill not found in global directory.",
        )

    # Check if already linked
    link_result = await db.execute(
        select(UserSkill).where(
            UserSkill.user_id == current_user.id,
            UserSkill.skill_id == payload.skill_id,
        )
    )
    existing_link = link_result.scalars().first()
    if existing_link:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Skill already linked to your profile.",
        )

    # Create link
    user_skill = UserSkill(
        user_id=current_user.id,
        skill_id=payload.skill_id,
        proficiency=payload.proficiency,
    )
    db.add(user_skill)
    await db.commit()
    
    return UserSkillOut(
        user_id=user_skill.user_id,
        skill_id=user_skill.skill_id,
        proficiency=user_skill.proficiency,
        acquired_at=user_skill.acquired_at,
        skill_name=skill.name,
        category=skill.category,
    )


@router.put("/update/{skill_id}", response_model=UserSkillOut)
async def update_user_skill_proficiency(
    skill_id: int,
    payload: UserSkillUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
) -> UserSkillOut:
    """Update the proficiency level of a linked skill."""
    result = await db.execute(
        select(UserSkill).where(
            UserSkill.user_id == current_user.id,
            UserSkill.skill_id == skill_id,
        )
    )
    user_skill = result.scalars().first()
    if not user_skill:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Skill is not linked to your profile.",
        )

    user_skill.proficiency = payload.proficiency
    await db.commit()

    skill_result = await db.execute(
        select(Skill).where(Skill.id == skill_id)
    )
    skill = skill_result.scalars().first()

    return UserSkillOut(
        user_id=user_skill.user_id,
        skill_id=user_skill.skill_id,
        proficiency=user_skill.proficiency,
        acquired_at=user_skill.acquired_at,
        skill_name=skill.name if skill else "Unknown",
        category=skill.category if skill else None,
    )


# Read list of all global skills available
@router.get("/directory")
async def get_skills_directory(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db)
):
    """Retrieve list of all available global skills (auto-seeds standard directory if empty)."""
    result = await db.execute(select(Skill))
    skills = result.scalars().all()
    
    if not skills:
        standard_skills = [
            Skill(
                name="Flutter / Dart",
                description="Cross-platform UI development SDK",
                category="Frontend",
            ),
            Skill(
                name="FastAPI / Python",
                description="High-performance async web framework",
                category="Backend",
            ),
            Skill(
                name="PostgreSQL",
                description="Advanced open source relational database",
                category="Database",
            ),
            Skill(
                name="Docker",
                description="OS-level container virtualization",
                category="DevOps",
            ),
            Skill(
                name="Git / Version Control",
                description="Distributed code tracking system",
                category="General",
            ),
            Skill(
                name="Golang",
                description="Highly scalable systems programming",
                category="Backend",
            ),
            Skill(
                name="React / TypeScript",
                description="Interactive single-page web framework",
                category="Frontend",
            ),
        ]
        db.add_all(standard_skills)
        await db.commit()
        
        result = await db.execute(select(Skill))
        skills = result.scalars().all()
        
    return [{"id": s.id, "name": s.name, "description": s.description, "category": s.category} for s in skills]
