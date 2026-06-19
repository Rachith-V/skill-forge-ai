import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
import firebase_admin

from app.core.config import settings

# Initialize Firebase Admin SDK with Project ID configuration
try:
    if settings.FIREBASE_PROJECT_ID:
        os.environ["GOOGLE_CLOUD_PROJECT"] = settings.FIREBASE_PROJECT_ID
        
    options = {
        'projectId': settings.FIREBASE_PROJECT_ID
    }
    firebase_admin.initialize_app(options=options)
except ValueError:
    pass  # Already initialized
from app.core.database import engine
from app.models.base import Base
from app.api.v1.auth import router as auth_router
from app.api.v1.ai import router as ai_router
from app.api.v1.skills import router as skills_router
from app.api.v1.goals import router as goals_router
from app.api.v1.habits import router as habits_router

app = FastAPI(
    title=settings.PROJECT_NAME,
    openapi_url=f"{settings.API_V1_STR}/openapi.json",
)

# Configure CORS (essential for mobile clients and web integrations)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Adjust in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


from sqlalchemy.future import select
from app.models.user import User
from app.core.security import get_password_hash
from app.core.database import SessionLocal

@app.on_event("startup")
async def startup_event():
    """Execute startup procedures, including database table verification/creation and seeding."""
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        
    # Seed a default demo developer user if the user table is empty
    async with SessionLocal() as db:
        result = await db.execute(select(User).limit(1))
        if not result.scalars().first():
            hashed_password = get_password_hash("Password123")
            demo_user = User(
                email="demo@skillforge.com",
                hashed_password=hashed_password,
                full_name="Demo Developer",
                is_active=True,
                is_superuser=True,
            )
            db.add(demo_user)
            await db.commit()
            print("Database successfully seeded with default developer: demo@skillforge.com / Password123")



# Mount routers
app.include_router(auth_router, prefix=f"{settings.API_V1_STR}/auth", tags=["auth"])
app.include_router(ai_router, prefix=f"{settings.API_V1_STR}/ai", tags=["ai"])
app.include_router(skills_router, prefix=f"{settings.API_V1_STR}/skills", tags=["skills"])
app.include_router(goals_router, prefix=f"{settings.API_V1_STR}/goals", tags=["goals"])
app.include_router(habits_router, prefix=f"{settings.API_V1_STR}/habits", tags=["habits"])


@app.get("/")
def root():
    return {"message": "Welcome to the SkillForge Enterprise API", "version": "1.0.0"}


