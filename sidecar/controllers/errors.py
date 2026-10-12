"""Errors controllers raise. `server.py` turns each into an HTTP status."""


class NotFound(Exception):
    """An id or path that doesn't exist (404)."""


class NotReady(Exception):
    """Something must be set up first, e.g. a model chosen in Settings (409)."""


class Invalid(Exception):
    """Input that can't be used (422)."""
