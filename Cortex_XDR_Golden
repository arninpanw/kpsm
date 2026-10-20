import os
import sys
import json
import asyncio
import platform
import subprocess
import aiohttp
import re
import ssl
import certifi
import truststore

from Utils.LoggerInstance import Logger
from Utils.url_validation import InvalidTenantURLError, normalize_tenant_url


class CortexClient:
    CERTIFICATE_ERROR_MESSAGE = "SSL certificate validation failed."

    def __init__(
        self,
        cortex_api_url: str = None,
        cortex_key: str = None,
        cortex_key_id: str = None,
        cortex_agent_mode: str = None,
        installer_name: str = "cortex_golden_image_installer",
        master_node: bool = False,
        all_nodes: bool = False,
        distribution_url: str = None,
    ):
        # SSL & Timeout Configuration
        self.ssl_context = truststore.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        self.ssl_context.load_verify_locations(cafile=certifi.where())
        self.timeout = aiohttp.ClientTimeout(
            total=3600, connect=300, sock_read=1800, sock_connect=300
        )
        self.logger = Logger()

        # OS Auto-Detection & Mode Assignment
        self.detected_os = platform.system().lower()  # 'linux', 'windows', 'darwin'
        self.system_arch = platform.machine().lower()  # 'x86_64', 'amd64', 'aarch64', etc.

        if not cortex_agent_mode:
            if "linux" in self.detected_os:
                self.cortex_agent_mode = "L"
            elif "windows" in self.detected_os:
                self.cortex_agent_mode = "W"
            else:
                self.cortex_agent_mode = "L"
        else:
            self.cortex_agent_mode = cortex_agent_mode

        # Direct Pre-Existing Distribution URL Support
        self.distribution_url = distribution_url

        # Tenant API Configuration
        self.cortex_api_url = (
            normalize_tenant_url(cortex_api_url) if cortex_api_url else None
        )
        if self.cortex_api_url:
            self._validate_url(self.cortex_api_url)

        self.cortex_key = cortex_key
        self.cortex_key_id = cortex_key_id
        self.master_node = master_node
        self.all_nodes = all_nodes
        self.installer_name = installer_name

        # API Definitions
        self.reference_apis = {
            "Get Versions": "/public_api/v1/distributions/get_versions",
            "Create Installer": "/public_api/v1/distributions/create",
            "Get Installer Status": "/public_api/v1/distributions/get_status",
            "Get Dist URL": "/public_api/v1/distributions/get_dist_url",
        }

        self.platform_types = {"H": None, "W": "windows", "L": "linux"}
        self.packages_types = {
            "H": "helm",
            "W": "standalone",
            "L": "standalone",
        }

        self.client_session = None

    def create_session(self):
        self.client_session = aiohttp.ClientSession(
            connector=aiohttp.TCPConnector(ssl=self.ssl_context),
            timeout=self.timeout,
            trust_env=True,
        )

    async def __aenter__(self):
        if not self.client_session:
            self.create_session()
        return self

    async def __aexit__(self, exc_type, exc_val, exc_tb):
        if self.client_session:
            await self.client_session.close()
            self.client_session = None

    def _validate_url(self, url: str) -> bool:
        cortex_url_re = re.compile(
            r"https://api-[a-zA-Z0-9\.-]+\.xdr\.[a-zA-Z0-9\.-]+\.paloaltonetworks\.com",
            re.IGNORECASE,
        )
        if not re.fullmatch(cortex_url_re, url):
            raise InvalidTenantURLError(
                "Cortex URL format does not match Palo Alto Networks tenant structure."
            )
        return True

    def detect_architecture_package(self) -> str:
        """Determines the correct payload format/architecture for distribution requests based on host OS."""
        if self.cortex_agent_mode == "W":
            return "arm" if "arm" in self.system_arch else "x64"
        elif self.cortex_agent_mode == "L":
            return (
                "aarch64_sh"
                if ("aarch64" in self.system_arch or "arm" in self.system_arch)
                else "sh"
            )
        return "txt"

    async def download_installer(
        self, target_filename: str = None
    ) -> str:
        """Downloads the installer using an already provided URL or by generating one via API."""
        if not self.client_session:
            self.create_session()

        download_url = self.distribution_url

        # Fetch presigned URL if not provided directly
        if not download_url:
            self.logger.info("No distribution URL provided. Fetching from Cortex Tenant API...")
            versions_raw = await self.get_xdr_versions()
            latest_version = await self.define_latest_version(
                json.loads(versions_raw)
            )

            dist_id = await self.create_xdr_distribution(latest_version)
            await asyncio.sleep(5)  # Brief wait for generation

            arch = self.detect_architecture_package()
            download_url = await self.get_presigned_xdr_distribution(
                dist_id, distribution_architecture=arch
            )

        # Download Binary
        headers = {}
        if self.cortex_key and self.cortex_key_id:
            headers = {
                "Authorization": self.cortex_key,
                "x-xdr-auth-id": self.cortex_key_id,
            }

        async with self.client_session.get(
            download_url, headers=headers
        ) as response:
            if response.status == 200:
                filename = target_filename
                if not filename:
                    if "content-disposition" in response.headers:
                        filename = (
                            response.headers["content-disposition"]
                            .split("filename=")[1]
                            .strip('"')
                        )
                    else:
                        ext = ".msi" if self.cortex_agent_mode == "W" else ".sh"
                        filename = f"cortex_installer{ext}"

                with open(filename, "wb") as f:
                    while True:
                        chunk = await response.content.read(8192)
                        if not chunk:
                            break
                        f.write(chunk)

                self.logger.info(
                    f"Successfully downloaded Cortex XDR Installer: {filename}"
                )
                return os.path.abspath(filename)
            else:
                raise ValueError(
                    f"Failed to download installer from URL. Status: {response.status}"
                )

    def install_and_prep_golden_image(
        self, installer_path: str, install_token: str
    ):
        """OS-Mindful Silent Installation and Cytool Golden Image Preparation."""
        self.logger.info(
            f"Starting automated deployment on OS platform: {self.detected_os}"
        )

        if "linux" in self.detected_os:
            # Linux Installation Flow
            os.chmod(installer_path, 0o755)
            cmd_install = f"sudo {installer_path} --install-token {install_token}"
            subprocess.run(cmd_install, shell=True, check=True)

            # Golden Image Prep (Linux)
            self.logger.info("Executing Cytool Golden Image Prep for Linux...")
            subprocess.run("sudo systemctl stop pmx", shell=True, check=False)
            subprocess.run(
                "sudo /opt/traps/bin/cytool gold image prep",
                shell=True,
                check=True,
            )

        elif "windows" in self.detected_os:
            # Windows Installation Flow
            cmd_install = f'msiexec.exe /i "{installer_path}" /qn /norestart INSTALL_TOKEN={install_token}'
            subprocess.run(cmd_install, check=True)

            # Golden Image Prep (Windows)
            self.logger.info(
                "Executing Cytool Golden Image Prep for Windows..."
            )
            subprocess.run("net stop pmx", shell=True, check=False)
            cytool_path = r"C:\Program Files\Palo Alto Networks\Traps\cytool.exe"
            subprocess.run(f'"{cytool_path}" gold image prep', check=True)

        self.logger.info("Golden Image preparation completed successfully.")

    # --- Standard API Call Helper Methods ---

    async def get_xdr_versions(self):
        url = self.cortex_api_url + self.reference_apis.get("Get Versions")
        headers = {
            "Authorization": self.cortex_key,
            "x-xdr-auth-id": self.cortex_key_id,
            "Content-Type": "application/json",
        }
        async with self.client_session.post(url, headers=headers) as resp:
            return await resp.text()

    async def create_xdr_distribution(self, version):
        url = self.cortex_api_url + self.reference_apis.get("Create Installer")
        headers = {
            "Authorization": self.cortex_key,
            "x-xdr-auth-id": self.cortex_key_id,
            "Content-Type": "application/json",
        }
        payload = {
            "request_data": {
                "name": self.installer_name,
                "package_type": self.packages_types.get(self.cortex_agent_mode),
                "platform": self.platform_types.get(self.cortex_agent_mode),
                "agent_version": version,
                "deployment_platform": "standard",
            }
        }
        async with self.client_session.post(
            url, headers=headers, json=payload
        ) as resp:
            data = await resp.json()
            return data.get("reply", {}).get("distribution_id")

    async def get_presigned_xdr_distribution(
        self, distribution_id, distribution_architecture
    ):
        url = self.cortex_api_url + self.reference_apis.get("Get Dist URL")
        headers = {
            "Authorization": self.cortex_key,
            "x-xdr-auth-id": self.cortex_key_id,
            "Content-Type": "application/json",
        }
        payload = {
            "request_data": {
                "distribution_id": distribution_id,
                "package_type": distribution_architecture,
            }
        }
        async with self.client_session.post(
            url, headers=headers, json=payload
        ) as resp:
            data = await resp.json()
            return data.get("reply", {}).get("distribution_url")

    async def define_latest_version(self, versions_dict):
        ref = {"W": "windows", "L": "linux"}
        target_platform = ref.get(self.cortex_agent_mode, "linux")
        available = versions_dict.get("reply", {}).get(target_platform, [])
        if not available:
            raise ValueError(
                f"No versions available for platform: {target_platform}"
            )

        # Simple semantic sort for highest version string
        available.sort(
            key=lambda v: [int(x) for x in v.split(".") if x.isdigit()],
            reverse=True,
        )
        return available[0]
