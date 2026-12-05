import logging
import sys


class _FlushingStreamHandler(logging.StreamHandler):
    def emit(self, record: logging.LogRecord) -> None:
        super().emit(record)
        self.flush()


def configure_logging(level: int = logging.INFO) -> None:
    """Configure stdout logging so every INFO/WARNING/ERROR line appears in Vercel Runtime Logs."""
    root = logging.getLogger()
    root.setLevel(level)

    if not any(isinstance(h, _FlushingStreamHandler) for h in root.handlers):
        handler = _FlushingStreamHandler(sys.stdout)
        handler.setLevel(level)
        handler.setFormatter(
            logging.Formatter(
                fmt="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
                datefmt="%Y-%m-%d %H:%M:%S",
            )
        )
        root.handlers.clear()
        root.addHandler(handler)

    # Reduce noisy third-party client logs while keeping our application logs clear
    logging.getLogger("httpx").setLevel(logging.WARNING)
    logging.getLogger("httpcore").setLevel(logging.WARNING)
