from pydantic import BaseModel


class PublishScheduledRequest(BaseModel):
    respect_schedule: bool = False


class PublishScheduledResponse(BaseModel):
    published_count: int
    drop_ids: list[str]
    push_notified: bool
