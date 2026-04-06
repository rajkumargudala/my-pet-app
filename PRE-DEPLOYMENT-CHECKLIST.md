# Azure DevOps Pipeline Pre-Deployment Checklist

## Pre-Setup Phase

### Infrastructure Requirements
- [ ] Azure DevOps Organization created
- [ ] Azure DevOps Project created
- [ ] Git repository created and source code pushed
- [ ] Build agent available (Linux, Ubuntu 20.04+)
- [ ] Staging VM provisioned and accessible
- [ ] Production VM provisioned and accessible

### Azure Cloud Resources
- [ ] Azure Resource Group created
- [ ] Storage Account created for artifact storage
- [ ] Container Registry (ACR) created
- [ ] Virtual Machines configured (Staging + Prod)
- [ ] Azure CLI installed and authenticated: `az login`

### AWS Cloud Resources
- [ ] AWS S3 bucket created for artifacts
- [ ] IAM role created for pipeline (OIDC or static credentials)
- [ ] AWS CLI configured: `aws configure`

### SonarQube Setup
- [ ] SonarQube instance deployed (cloud or on-premises)
- [ ] SonarQube database configured and running
- [ ] User account created with ADMIN permissions
- [ ] Token generated for pipeline access
- [ ] Quality gates configured for project
- [ ] Test coverage threshold set (default: 70%)

---

## Service Connection Configuration

### 1. SonarQube Service Connection
- [ ] Service connection name: `sonarqube-service-connection`
- [ ] SonarQube server URL: `https://your-sonarqube.com`
- [ ] Authentication method: Personal Access Token
- [ ] Token: Generated from SonarQube Admin panel
- [ ] Test connection: ✓ Successful
- [ ] Save and verify in Azure DevOps

### 2. Azure ACR Service Connection
- [ ] Service connection name: `azure-acr-service-connection`
- [ ] Registry type: Azure Container Registry
- [ ] Azure subscription: Selected
- [ ] Azure Container Registry: `devsecopsacrtest`
- [ ] Test connection: ✓ Successful

### 3. Docker Hub Service Connection
- [ ] Service connection name: `dockerhub-service-connection`
- [ ] Registry type: Docker Hub
- [ ] Docker ID: Your Docker Hub username
- [ ] Password/PAT: Docker Hub Personal Access Token
- [ ] Test connection: ✓ Successful

### 4. Azure Storage Service Connection
- [ ] Service connection name: `azure-service-connection`
- [ ] Service Principal: Created and assigned
- [ ] Permissions: Storage Blob Data Contributor
- [ ] Test connection: ✓ Successful

---

## Variable Groups Configuration

### Variable Group: `sonarqube-secrets`
```
SONARQUBE_HOST_URL = https://your-sonarqube.com
SONARQUBE_PROJECT_KEY = spring-boot-app
```
- [ ] Created in Project Settings → Pipeline Settings → Variable groups
- [ ] Variables marked as secret: ✓

### Variable Group: `aws-secrets`
```
AWS_ACCOUNT_ID = 123456789012
aws-s3-bucket = your-artifacts-bucket
AWS_ROLE_ARN = arn:aws:iam::123456789012:role/AzureDevOpsRole (if using OIDC)
```
- [ ] Created in Project Settings
- [ ] Variables marked as secret: ✓

### Variable Group: `azure-secrets`
```
azure-storage-account = yourStorageAccount
azure-storage-key = [Generate from Storage Account Keys]
staging-hostname = staging-vm.yourdomain.com
```
- [ ] Created in Project Settings
- [ ] Storage key marked as secret: ✓
- [ ] Hostname accessible via DNS: ✓

---

## Build Agent Setup

### Agent Installation
- [ ] Build agent installed on Linux VM
- [ ] Agent pool created: `ProdAgentPool`
- [ ] Agent registered to pool: ✓
- [ ] Agent capabilities verified

### Agent Capabilities & Tools

**Java**
- [ ] Java 17 installed: `java -version`
- [ ] JAVA_HOME configured: `echo $JAVA_HOME`
- [ ] Maven can find JDK: `mvn -version`

**Maven**
- [ ] Maven 3.6+ installed: `mvn --version`
- [ ] settings.xml placed in secure file storage
- [ ] Maven Central repo accessible
- [ ] Nexus/Artifactory configured (if using)

**Docker**
- [ ] Docker installed: `docker --version`
- [ ] Docker daemon running: `docker ps`
- [ ] Build agent user in docker group: `groups ubuntu`
- [ ] Docker Hub login configured: `docker login`

**Git**
- [ ] Git installed: `git --version`
- [ ] SSH key configured for GitHub/Azure Repos
- [ ] Git credentials configured

**Terraform**
- [ ] Terraform installed: `terraform --version`
- [ ] AWS/Azure credentials configured

**Trivy**
- [ ] Trivy installed: `trivy version`
- [ ] Or auto-installed via apt in pipeline

### Agent Demands (Pool Configuration)
```yaml
Agent.OS: Linux
JDK: 17
Docker: Yes
```
- [ ] Configured in agent pool settings
- [ ] Pipeline can find agent with demands

---

## Source Code Repository Setup

### Repository Structure
```
your-repo/
├── Dockerfile                 # Docker image definition
├── pom.xml                    # Maven configuration
├── src/
│   ├── main/
│   │   └── java/             # Source code
│   └── test/
│       └── java/             # Unit tests
├── settings.xml              # Maven settings (in secure file storage)
└── azure-pipelines.yml       # Pipeline definition
```

### Files to Create/Verify
- [ ] Dockerfile exists and valid
- [ ] pom.xml configured:
  - [ ] Maven plugins: maven-compiler, maven-surefire, maven-shade
  - [ ] Dependencies: Spring Boot, Testing frameworks
  - [ ] Version: Matches app version
- [ ] application.properties with profiles:
  - [ ] application-dev.properties
  - [ ] application-staging.properties
  - [ ] application-production.properties
- [ ] Maven settings.xml in Azure DevOps Secure Files
- [ ] Unit tests runnable: `mvn test`

### Dockerfile Requirements
```dockerfile
FROM openjdk:17-slim-bullseye
WORKDIR /app
COPY app.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```
- [ ] Base image is Java 17
- [ ] JAR copied from build output
- [ ] Port 8080 exposed
- [ ] No root user (add USER statement if possible)

---

## Environment-Specific Setup

### Staging Environment

**Staging VM**
- [ ] OS: Ubuntu 20.04 or later
- [ ] Java 17: `java -version`
- [ ] Memory: 2GB+
- [ ] Disk: 10GB+ free
- [ ] Ports open: 8080 (application), 22 (SSH)

**Staging Application Configuration**
- [ ] Log directory created: `sudo mkdir -p /var/log/spring-app`
- [ ] Log directory writable: `sudo chmod 755 /var/log/spring-app`
- [ ] Database configured and accessible
- [ ] Spring profile: `staging`
- [ ] Health check endpoint: `/actuator/health`

**Staging Network**
- [ ] VM reachable from build agent
- [ ] Firewall allows port 8080
- [ ] DNS record (if using hostname): `staging-vm.domain.com`
- [ ] Health check from agent succeeds

### Production Environment

**Production VM**
- [ ] OS: Ubuntu 20.04 or later
- [ ] Java 17: `java -version`
- [ ] Memory: 4GB+ (per expected load)
- [ ] Disk: 20GB+ free
- [ ] Ports open: 8080 (application), 22 (SSH, restricted)

**Production Application Configuration**
- [ ] Log directory: `/var/log/spring-app`
- [ ] Backup directory: `/opt/backups/spring-boot-app`
- [ ] Database configured and tested
- [ ] Spring profile: `production`
- [ ] Health check endpoint: `/actuator/health`
- [ ] JVM tuning: `-Xmx2048m -Xms1024m -XX:+UseG1GC`

**Production Database**
- [ ] Database server running and accessible
- [ ] Database user credentials secure
- [ ] Connection pooling configured
- [ ] Backup automation in place
- [ ] Database version matches application requirements

**Production Network Security**
- [ ] VM not directly internet-facing (behind load balancer)
- [ ] Firewall restricts SSH to admin IPs only
- [ ] Application port (8080) behind load balancer
- [ ] SSL/TLS configured on load balancer
- [ ] Monitoring and logging configured

---

## Secure Files Setup

### Upload Maven Settings
1. [ ] Go to Project Settings → Secure files
2. [ ] Upload `maven-settings.xml`
3. [ ] File contains:
   - [ ] Maven repository credentials
   - [ ] Nexus/Artifactory repo URLs
   - [ ] Proxy settings (if needed)

### Verify in Pipeline
- [ ] `DownloadSecureFile@1` task finds the file
- [ ] File copied to `~/.m2/settings.xml`
- [ ] Maven build succeeds with settings

---

## Pipeline File Setup

### azure-pipelines.yml Placement
- [ ] File location: Repository root
- [ ] Filename: `azure-pipelines.yml` (exact case)
- [ ] Content: Production pipeline YAML provided
- [ ] Committed to default branch

### Pipeline Configuration in Azure DevOps
1. [ ] Go to Pipelines → Create new
2. [ ] Select repository
3. [ ] Select existing YAML file: `azure-pipelines.yml`
4. [ ] Review configuration
5. [ ] Set branch policies to require successful build
6. [ ] Save pipeline

---

## Testing & Validation

### Manual Agent Validation
Run on build agent:
```bash
# Test all tools
bash pipeline-troubleshoot.sh --all

# Should show all tools installed and working
```

### Pipeline Dry Run
- [ ] Create feature branch
- [ ] Trigger build manually
- [ ] Monitor all stages:
  - [ ] AgentValidation: ✓ Pass
  - [ ] StaticCodeAnalysis: ✓ Pass
  - [ ] BuildAndPublishArtifacts: ✓ Pass
  - [ ] ContainerBuildAndScan: ✓ Pass
  - [ ] PushToRegistries: ✓ Pass
  - [ ] DistributeArtifacts: ✓ Pass
  - [ ] DeployToStaging: ✓ Pass
  - [ ] SecurityTesting: ✓ Pass
  - [ ] DeployToProduction: ✓ Pass (skip if not prod branch)

### Artifact Verification
- [ ] Check artifact in Azure DevOps → Artifacts
- [ ] Download and verify JAR: `jar tf app.jar | head`
- [ ] Verify Docker image in ACR: `az acr repository show -n devsecopsacrtest -r myapp`
- [ ] Verify files in Azure Blob Storage
- [ ] Verify files in AWS S3

### Deployment Verification
**Staging**
- [ ] SSH to staging VM
- [ ] Check running process: `ps aux | grep java`
- [ ] Check logs: `tail -50 /var/log/spring-app/app.log`
- [ ] Health check: `curl http://localhost:8080/actuator/health`
- [ ] Verify application works: Test endpoints

**Production (on first run)**
- [ ] SSH to production VM
- [ ] Check running process: `ps aux | grep java`
- [ ] Check logs: `tail -50 /var/log/spring-app/app.log`
- [ ] Health check: `curl http://localhost:8080/actuator/health`
- [ ] Verify backup created: `ls -la /opt/backups/spring-boot-app/`

---

## Security Checklist

### Credentials & Secrets
- [ ] No hardcoded credentials in YAML
- [ ] All secrets in Variable Groups or Service Connections
- [ ] Database passwords in Key Vault or secrets
- [ ] AWS credentials using OIDC (preferred) or secret variables
- [ ] Secrets are masked in pipeline logs

### RBAC & Permissions
- [ ] Build agent user in docker group
- [ ] Service principals have minimal permissions
- [ ] Production VM access restricted (SSH key only)
- [ ] Azure DevOps pipeline permissions configured

### Code Quality
- [ ] SonarQube quality gate enforced
- [ ] No critical vulnerabilities in Trivy scan
- [ ] Unit test coverage > 70%
- [ ] All tests passing

### Container Security
- [ ] Container image scanned with Trivy
- [ ] No CRITICAL vulnerabilities
- [ ] Non-root user in Dockerfile (if possible)
- [ ] Image layers minimized

---

## Post-Deployment Monitoring

### Application Health
- [ ] Set up health check monitoring
- [ ] Configure alerting for health check failures
- [ ] Monitor logs for errors: `tail -f /var/log/spring-app/app.log`

### Pipeline Monitoring
- [ ] Monitor pipeline success rate
- [ ] Alert on build failures
- [ ] Track artifact storage costs
- [ ] Monitor VM resource usage

### Metrics to Track
- [ ] Build time per stage
- [ ] Artifact sizes
- [ ] Docker image size
- [ ] Deployment success rate
- [ ] Rollback frequency

---

## Troubleshooting Quick Links

| Issue | Resolution |
|-------|-----------|
| Agent not found | Run `pipeline-troubleshoot.sh --all` on agent |
| Docker build fails | Check `docker ps`, increase disk space |
| SonarQube timeout | Increase `pollingTimeoutSec` in pipeline |
| Health check fails | Check logs, verify database connectivity |
| AWS upload fails | Verify IAM role, check S3 bucket policy |
| Maven build slow | Clear cache: `rm -rf ~/.m2/repository` |
| Artifact download fails | Verify artifact naming matches task output |

---

## Sign-Off Checklist

- [ ] All prerequisites completed
- [ ] Service connections tested and working
- [ ] Agent successfully running test build
- [ ] Staging deployment verified
- [ ] Production environment ready
- [ ] Security review completed
- [ ] Team trained on pipeline operations
- [ ] Runbooks documented
- [ ] Monitoring and alerting configured
- [ ] Backup/recovery procedure documented

**Signed off by**: ___________________  
**Date**: ___________________  
**Ready for Production**: ✓ Yes / ☐ No

---

## Support Contacts

| Role | Contact | Availability |
|------|---------|--------------|
| DevOps Lead | | |
| On-Call Engineer | | |
| SonarQube Admin | | |
| AWS Account Owner | | |
| Azure Subscription Owner | | |

---

## Next Steps After Approval

1. Merge pipeline YAML to main branch
2. Configure branch policies requiring successful build
3. Train team on pipeline usage
4. Set up monitoring and alerting
5. Create runbooks for common issues
6. Schedule monthly maintenance window
7. Plan for CI/CD pipeline optimization

---

**Document Version**: 1.0  
**Last Updated**: 2024-04-06  
**Next Review**: 2024-07-06
