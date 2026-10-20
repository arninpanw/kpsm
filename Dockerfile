# Step 1: Define Build Arguments
ARG BASE_IMAGE=ubuntu:22.04
FROM ${BASE_IMAGE} AS base

# Set non-interactive mode for automated package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install essential runtime prerequisites for the Cortex agent & app
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    iproute2 \
    procps \
    libpam0g \
    && rm -rf /var/lib/apt/lists/*

# Step 2: Inject Cortex XDR Instructions
# The build script will pass the API snippet contents via this argument or file
ARG CORTEX_SNIPPET=""
RUN if [ -n "$CORTEX_SNIPPET" ]; then \
      echo "Applying Cortex XDR installation steps..."; \
      eval "$CORTEX_SNIPPET"; \
    fi

# Step 3: Application Setup
WORKDIR /app
# Example app entry/command (replace with your application binary or script)
CMD ["sh", "-c", "echo 'Container started with Cortex XDR agent running...' && sleep infinity"]
