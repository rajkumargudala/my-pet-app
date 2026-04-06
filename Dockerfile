# Multi-stage Dockerfile for Spring Boot Pet Clinic Application
# This Dockerfile optimizes for minimal image size and security

# Build Stage - Optional if JAR is already built by Maven
# ARG JAVA_VERSION=17
# FROM openjdk:${JAVA_VERSION}-slim-bullseye as builder
# WORKDIR /build
# COPY pom.xml .
# COPY .mvn .mvn/
# COPY src src/
# RUN ./mvnw clean package -DskipTests -q

# ============================================================================
# Production Stage - Minimal, Secure Runtime
# ============================================================================
ARG JAVA_VERSION=17
FROM openjdk:${JAVA_VERSION}-slim-bullseye

# Metadata
LABEL maintainer="DevOps Team"
LABEL description="Spring Boot Pet Clinic Application"
LABEL version="3.4.0"

# Security: Create non-root user
RUN groupadd -r petclinic && useradd -r -g petclinic petclinic

# Set working directory
WORKDIR /app

# Copy pre-built JAR from Maven
ARG JAR_FILE=petclinic.jar
COPY ${JAR_FILE} app.jar

# Ownership to non-root user
RUN chown -R petclinic:petclinic /app

# Create log directory
RUN mkdir -p /var/log/petclinic && \
    chown -R petclinic:petclinic /var/log/petclinic

# Switch to non-root user
USER petclinic

# Health check - Pet Clinic actuator endpoint
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD curl -f http://localhost:8080/actuator/health || exit 1

# Expose port
EXPOSE 8080

# JVM Arguments for optimal performance
ENV JAVA_OPTS="-XX:+UseG1GC \
               -XX:MaxGCPauseMillis=200 \
               -XX:+ParallelRefProcEnabled \
               -XX:+UnlockDiagnosticVMOptions \
               -XX:G1NewCollectionPercentage=30 \
               -XX:InitialHeapSize=512M \
               -XX:MaxHeapSize=2048M"

# Spring Boot specific settings
ENV SPRING_APPLICATION_JSON='{"spring":{"profiles":{"active":"docker"}}}'

# Application entry point
ENTRYPOINT ["java", "-jar", "app.jar"]
