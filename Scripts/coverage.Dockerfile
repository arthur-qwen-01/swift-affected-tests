# The swift:6.2 image with python3, which Scripts/coverage-report.py needs, for
# `Scripts/coverage.sh --docker`. Docker builds it once and keeps it.
FROM swift:6.2
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 \
    && rm -rf /var/lib/apt/lists/*
