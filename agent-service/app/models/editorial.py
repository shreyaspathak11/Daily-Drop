from typing import Literal

from pydantic import BaseModel, Field

RejectionType = Literal["none", "duplicate", "unnecessary", "mixed_info"]


class EditorialDecision(BaseModel):
    id: str
    keep: bool = True
    rejection_type: RejectionType = "none"
    reason: str = ""


class EditorialFilterSummary(BaseModel):
    total_evaluated: int = 0
    kept_count: int = 0
    rejected_count: int = 0
    duplicate_count: int = 0
    unnecessary_count: int = 0
    mixed_info_count: int = 0
    tokens_used: int = 0
    decisions: list[EditorialDecision] = Field(default_factory=list)


class FilterDraftsRequest(BaseModel):
    limit: int = Field(default=30, ge=1, le=80)
    dry_run: bool = False


class FilterDraftsResponse(BaseModel):
    dry_run: bool
    summary: EditorialFilterSummary
    rejected_drop_ids: list[str] = Field(default_factory=list)
