"""
Copyright 2025-Present Palo Alto Networks, Inc.
"""

import string


class InvalidTenantURLError(ValueError):
    """
    Class DocString - InvalidTenantURLError Class

    Exception raised when a tenant URL provided by the user does not match the expected
    format for Prisma Cloud or Cortex Cloud.
    """


def normalize_tenant_url(url: str) -> str:
    """
    Function DocString - normalize_tenant_url

    Removes leading and trailing whitespace and slashes from a URL provided by the user,
    so copy/paste artifacts (spaces, line breaks, trailing "/") do not cause false
    validation errors or malformed endpoints.

    ----------
    Parameters
    ----------
    url : str
        URL provided by the user. None is treated as an empty string.

    ----------
    Returns
    ----------
    str
        Normalized URL
    """

    return (url or "").strip(string.whitespace + "/")
