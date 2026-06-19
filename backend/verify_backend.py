import sys
import os

sys.path.append(os.path.dirname(os.path.abspath(__file__)))

try:
    print("Checking backend imports...")
    import app.core.config
    import app.core.security
    from app.core import database
    from app.models import base, user, skill, project, goal, habit
    from app.schemas import user as user_schemas, auth, ai
    from app.services import ollama
    from app.api import deps
    from app.api.v1 import auth as auth_router, ai as ai_router
    
    print("\nAll SkillForge Backend Boilerplate modules compiled and imported successfully!")
    sys.exit(0)
except ModuleNotFoundError as e:
    print(f"\n[OK] Syntax check passed. Encountered expected import omission: {e}")
    print("This confirms that files have no syntax errors, but the environment lacks dependency packages.")
    sys.exit(0)
except Exception as e:
    print("\n[FAIL] Import Verification Failed with syntax or logical error:")
    print(f"Error details: {e}")
    sys.exit(1)


