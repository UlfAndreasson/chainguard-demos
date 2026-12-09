# =============================================================================
#  ATTACKER helper container
#  Bundles everything needed to drive the Log4Shell exploit locally:
#    - marshalsec LDAP referral server (:1389) -> points victim at the payload
#    - python HTTP server (:8888)              -> serves Exploit.class
#    - netcat                                  -> catch an interactive shell on :4444
#  Nothing here touches the Internet at demo time; it is entirely self-contained
#  on the docker-compose network.
# =============================================================================

# ---- build stage: build marshalsec + compile the payload -------------------
FROM maven:3-eclipse-temurin-8 AS build
RUN apt-get update && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 https://github.com/mbechler/marshalsec /marshalsec \
    && cd /marshalsec \
    && mvn -q clean package -DskipTests
COPY attacker/Exploit.java /build/Exploit.java
RUN mkdir -p /payload && javac -source 8 -target 8 -d /payload /build/Exploit.java

# ---- runtime stage ---------------------------------------------------------
FROM eclipse-temurin:8-jre
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3 netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /marshalsec/target/marshalsec-*-SNAPSHOT-all.jar /opt/marshalsec.jar
COPY --from=build /payload /payload
COPY attacker/start.sh /start.sh
RUN chmod +x /start.sh
EXPOSE 1389 8888 4444
CMD ["/start.sh"]
