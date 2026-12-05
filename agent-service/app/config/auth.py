import logging

from fastapi import Depends, Header, HTTPException, status

from app.config.settings import Settings, get_settings

logger = logging.getLogger("daily_drop.auth")


def verify_admin_api_key(
    x_admin_api_key: str | None = Header(default=None, alias="X-ADMIN-API-KEY"),
    current_settings: Settings = Depends(get_settings),
) -> None:
    if not x_admin_api_key or x_admin_api_key != current_settings.admin_api_key:
        logger.warning("Rejected unauthorized admin request")
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing X-ADMIN-API-KEY header.",
        )
