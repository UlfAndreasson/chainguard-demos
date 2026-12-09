# =============================================================================
#  VULNERABLE "before" image
#  - Legacy base image (openjdk:8u181, pre-8u191) with hundreds of OS CVEs
#  - Log4j 2.14.1  -> CVE-2021-44228 (Log4Shell)
#  Build context must be the repository root:
#    docker build -f vulnerable/Dockerfile -t login-demo:vulnerable .
# =============================================================================

# ---- build stage: compile the fat JAR with Log4j 2.14.1 --------------------
FROM maven:3-eclipse-temurin-8 AS build
WORKDIR /src
COPY app/pom.xml .
COPY app/src ./src
RUN mvn -q -DskipTests -Dlog4j.version=2.14.1 clean package

# ---- runtime stage: deliberately old, vulnerable JRE -----------------------
# openjdk:8u181 predates 8u191, so com.sun.jndi.ldap.object.trustURLCodebase
# defaults to true and remote-codebase JNDI loading works out of the box.
FROM openjdk:8u181-jdk-alpine
WORKDIR /app
COPY --from=build /src/target/login-demo.jar /app/app.jar
ENV PORT=8080
EXPOSE 8080
# The trust flags are set explicitly so the demo is reliable even if the base
# image is ever swapped for a slightly newer 8uXXX tag.
ENTRYPOINT ["java", \
  "-Dcom.sun.jndi.ldap.object.trustURLCodebase=true", \
  "-Dcom.sun.jndi.rmi.object.trustURLCodebase=true", \
  "-Dapp.log4j=2.14.1", \
  "-jar", "/app/app.jar"]
