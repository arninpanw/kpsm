import asyncio
import os
import sys
from cortex_client import CortexClient

async def main():
    # Retrieve runtime configuration from GitHub Actions environment
    dist_url = os.getenv("CORTEX_DISTRIBUTION_URL", None)
    install_token = os.getenv("CORTEX_INSTALL_TOKEN")
    api_url = os.getenv("CORTEX_API_URL", None)
    key = os.getenv("CORTEX_KEY", None)
    key_id = os.getenv("CORTEX_KEY_ID", None)

    if not install_token:
        print("[ERROR] CORTEX_INSTALL_TOKEN environment variable is required.")
        sys.exit(1)

    async with CortexClient(
        cortex_api_url=api_url,
        cortex_key=key,
        cortex_key_id=key_id,
        distribution_url=dist_url,
    ) as client:
        # 1. Automatically detect host OS/arch and download installer
        installer_path = await client.download_installer()

        # 2. Run silent install and cytool gold image prep
        client.install_and_prep_golden_image(installer_path, install_token)

if __name__ == "__main__":
    asyncio.run(main())
