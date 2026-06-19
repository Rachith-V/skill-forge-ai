import time
import httpx
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import jwt, JWTError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.future import select

GOOGLE_CERTS_URL = "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com"
_certs_cache = {}
_certs_expire_at = 0

async def get_google_public_key(kid: str) -> str:
    global _certs_cache, _certs_expire_at
    now = time.time()
    if not _certs_cache or now > _certs_expire_at:
        try:
            async with httpx.AsyncClient(timeout=5.0) as client:
                resp = await client.get(GOOGLE_CERTS_URL)
                if resp.status_code == 200:
                    _certs_cache = resp.json()
                    cache_control = resp.headers.get("Cache-Control", "")
                    max_age = 3600
                    for part in cache_control.split(","):
                        if "max-age" in part:
                            try:
                                max_age = int(part.split("=")[1].strip())
                            except Exception:
                                pass
                    _certs_expire_at = now + max_age
                else:
                    raise Exception(f"Status code {resp.status_code}")
        except Exception as e:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=f"Failed to fetch Firebase public certificates: {str(e)}",
            )
            
    key = _certs_cache.get(kid)
    if not key:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Firebase ID Token verification failed: Public key for kid {kid} not found.",
        )
    return key

from app.core.config import settings
from app.core.database import get_db
from app.models.user import User

reusable_oauth2 = OAuth2PasswordBearer(
    tokenUrl=f"{settings.API_V1_STR}/auth/login"
)


async def get_current_user(
    db: AsyncSession = Depends(get_db),
    token: str = Depends(reusable_oauth2)
) -> User:
    """Dependency to retrieve the currently authenticated user, cryptographically routing local JWT and Firebase ID Tokens."""
    
    try:
        # Inspect the JWT header to identify the signing algorithm
        header = jwt.get_unverified_header(token)
        alg = header.get("alg")
    except JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token format.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # 1. Local JWT Token (HS256)
    if alg == "HS256":
        try:
            payload = jwt.decode(
                token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM]
            )
            user_id = payload.get("sub")
            if not user_id:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Invalid local session payload.",
                )
                
            result = await db.execute(
                select(User).where(User.id == int(user_id))
            )
            user = result.scalars().first()
            
            if not user:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="User session expired or user deleted.",
                )
                
            if not user.is_active:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST, detail="Inactive user"
                )
            return user
        except JWTError as e:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail=f"Local session expired or invalid: {str(e)}",
                headers={"WWW-Authenticate": "Bearer"},
            )

    # 2. Firebase ID Token (RS256)
    else:
        try:
            header = jwt.get_unverified_header(token)
            kid = header.get("kid")
            if not kid:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Firebase token missing kid header.",
                )
            
            public_key = await get_google_public_key(kid)
            
            project_id = settings.FIREBASE_PROJECT_ID
            if not project_id:
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="FIREBASE_PROJECT_ID is not configured on this server.",
                )

            # Manually decode and verify signature, audience, and issuer using standard RS256
            decoded_token = jwt.decode(
                token,
                public_key,
                algorithms=["RS256"],
                audience=project_id,
                issuer=f"https://securetoken.google.com/{project_id}"
            )
            
            email = decoded_token.get("email")
            if not email:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Firebase token missing email claim.",
                )
                
            result = await db.execute(
                select(User).where(User.email == email)
            )
            user = result.scalars().first()

            if not user:
                user = User(
                    email=email,
                    hashed_password="firebase-managed",
                    full_name=decoded_token.get("name", email.split("@")[0]),
                    is_active=True,
                    is_superuser=False,
                )
                db.add(user)
                await db.commit()
                await db.refresh(user)

            if not user.is_active:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST, detail="Inactive user"
                )
                
            return user
        except JWTError as e:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail=f"Firebase verification failed: {str(e)}",
                headers={"WWW-Authenticate": "Bearer"},
            )
