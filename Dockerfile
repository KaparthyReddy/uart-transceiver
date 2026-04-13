FROM ubuntu:22.04
RUN apt-get update && \
    apt-get install -y --no-install-recommends iverilog && \
    rm -rf /var/lib/apt/lists/*
WORKDIR /sim
COPY . .
RUN chmod +x run.sh
CMD ["./run.sh"]
