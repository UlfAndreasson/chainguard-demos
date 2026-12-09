# =============================================================================
#  HARDENED "after" image  (Chainguard)
#  - Chainguard JRE base image: minimal, nonroot, 0 / near-0 known CVEs
#  - Log4j 2.17.1 (patched) -> the same Log4Shell request is logged harmlessly
#  Same application source as the vulnerable image. Only the base image and the
#  Log4j version change.
#    docker build -f hardened/Dockerfile -t login-demo:hardened .
# =============================================================================

# ---- build stage: compile the fat JAR with patched Log4j 2.17.1 ------------
FROM maven:3-eclipse-temurin-8 AS build
WORKDIR /src
COPY app/pom.xml .
COPY app/src ./src
RUN mvn -q -DskipTests -Dlog4j.version=2.17.1 clean package

# ---- runtime stage: Chainguard hardened JRE --------------------------------
# cgr.dev/chainguard/jre is distroless-style, runs as nonroot (uid 65532),
# and its ENTRYPOINT is already "java", so we only supply arguments.
FROM cgr.dev/chainguard/jre:latest
WORKDIR /app
COPY --from=build /src/target/login-demo.jar /app/app.jar
ENV PORT=8080
EXPOSE 8080
CMD ["-Dapp.log4j=2.17.1", "-jar", "/app/app.jar"]
