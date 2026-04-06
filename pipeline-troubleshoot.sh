#!/bin/bash

################################################################################
# Azure DevOps Pipeline Troubleshooting Script
# Purpose: Diagnose common build agent and pipeline issues
# Usage: ./pipeline-troubleshoot.sh [option]
################################################################################

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo ""
    echo -e "${BLUE}=== $1 ===${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Main diagnostic functions
check_system_info() {
    print_header "System Information"
    
    echo "OS: $(lsb_release -d | cut -f2)"
    echo "Kernel: $(uname -r)"
    echo "Hostname: $(hostname)"
    echo "IP Address: $(hostname -I)"
}

check_disk_space() {
    print_header "Disk Space"
    
    df -h
    
    # Check if low on space
    USAGE=$(df / | awk 'NR==2 {print $5}' | sed 's/%//')
    if [ "$USAGE" -gt 80 ]; then
        print_error "Low disk space: ${USAGE}% used"
        return 1
    else
        print_success "Disk space healthy: ${USAGE}% used"
    fi
}

check_java() {
    print_header "Java Installation"
    
    if command -v java &> /dev/null; then
        JAVA_VERSION=$(java -version 2>&1 | grep -oP 'version "\K[^"]*')
        echo "Java found: $JAVA_VERSION"
        
        if [[ $JAVA_VERSION == 17* ]]; then
            print_success "Java version is 17.x"
        else
            print_warning "Expected Java 17.x but found $JAVA_VERSION"
        fi
        
        java -version
    else
        print_error "Java not found. Install with: sudo apt-get install openjdk-17-jdk"
        return 1
    fi
}

check_maven() {
    print_header "Maven Installation"
    
    if command -v mvn &> /dev/null; then
        MVN_VERSION=$(mvn --version | head -1)
        echo "$MVN_VERSION"
        print_success "Maven is installed"
        
        # Test Maven
        echo ""
        echo "Testing Maven central repository access..."
        if mvn dependency:get -Dartifact=junit:junit:4.13.2 -q 2>/dev/null; then
            print_success "Maven can reach central repository"
        else
            print_warning "Maven may have network issues"
        fi
    else
        print_error "Maven not found. Install with: sudo apt-get install maven"
        return 1
    fi
}

check_docker() {
    print_header "Docker Installation"
    
    if command -v docker &> /dev/null; then
        echo "Docker version:"
        docker --version
        print_success "Docker is installed"
        
        # Check if daemon is running
        if docker ps &> /dev/null; then
            print_success "Docker daemon is running"
            
            echo ""
            echo "Docker images:"
            docker images | head -5
            
            echo ""
            echo "Docker containers:"
            docker ps -a | head -5
            
            # Check disk usage
            echo ""
            DOCKER_DISK=$(docker system df | grep -oP 'BuildCache\s+\K[^ ]*')
            echo "Docker disk usage: $DOCKER_DISK"
            
            if [ -z "$DOCKER_DISK" ]; then
                print_warning "Could not determine Docker disk usage"
            fi
        else
            print_error "Docker daemon is not running. Start with: sudo systemctl start docker"
            return 1
        fi
    else
        print_error "Docker not found. Install from: https://docs.docker.com/engine/install/"
        return 1
    fi
}

check_git() {
    print_header "Git Installation"
    
    if command -v git &> /dev/null; then
        echo "Git version:"
        git --version
        print_success "Git is installed"
        
        # Check git config
        echo ""
        echo "Git configuration:"
        git config --global user.name || echo "User name not set"
        git config --global user.email || echo "User email not set"
    else
        print_error "Git not found. Install with: sudo apt-get install git"
        return 1
    fi
}

check_terraform() {
    print_header "Terraform Installation"
    
    if command -v terraform &> /dev/null; then
        echo "Terraform version:"
        terraform --version
        print_success "Terraform is installed"
    else
        print_warning "Terraform not found. Install from: https://www.terraform.io/downloads.html"
    fi
}

check_trivy() {
    print_header "Trivy Installation"
    
    if command -v trivy &> /dev/null; then
        echo "Trivy version:"
        trivy --version
        print_success "Trivy is installed"
    else
        print_warning "Trivy not found. Install with: sudo apt-get install trivy"
        echo "Or manually:"
        echo "  wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo apt-key add -"
        echo "  echo 'deb https://aquasecurity.github.io/trivy-repo/deb focal main' | sudo tee -a /etc/apt/sources.list.d/trivy.list"
        echo "  sudo apt-get update && sudo apt-get install trivy"
    fi
}

check_permissions() {
    print_header "File Permissions"
    
    echo "Current user: $(whoami)"
    echo "User groups: $(groups)"
    
    # Check Docker group
    if id -nG "$(whoami)" | grep -qw docker; then
        print_success "User is in docker group"
    else
        print_warning "User is not in docker group. Run: sudo usermod -aG docker $(whoami)"
    fi
    
    # Check home directory
    HOME_PERM=$(stat -c %a ~)
    echo "Home directory permissions: $HOME_PERM"
    
    # Check .m2 directory
    if [ -d ~/.m2 ]; then
        M2_PERM=$(stat -c %a ~/.m2)
        echo ".m2 directory permissions: $M2_PERM"
    fi
}

check_network() {
    print_header "Network Connectivity"
    
    echo "Testing connectivity to common services..."
    echo ""
    
    # DNS
    if nslookup google.com &>/dev/null; then
        print_success "DNS resolution working"
    else
        print_error "DNS resolution failed"
        return 1
    fi
    
    # Maven Central
    if timeout 5 curl -s -o /dev/null -w "%{http_code}" https://repo1.maven.org/maven2/ | grep -q "200"; then
        print_success "Maven Central reachable"
    else
        print_warning "Maven Central might be unreachable"
    fi
    
    # Docker Hub
    if timeout 5 curl -s -o /dev/null -w "%{http_code}" https://index.docker.io/v1/ | grep -q "401"; then
        print_success "Docker Hub reachable"
    else
        print_warning "Docker Hub might be unreachable"
    fi
    
    # Azure DevOps
    if timeout 5 curl -s -o /dev/null -w "%{http_code}" https://dev.azure.com/ | grep -q "200"; then
        print_success "Azure DevOps reachable"
    else
        print_warning "Azure DevOps might be unreachable"
    fi
}

clean_docker() {
    print_header "Cleaning Docker Resources"
    
    echo "Removing unused Docker images..."
    docker image prune -a -f
    
    echo "Removing unused volumes..."
    docker volume prune -f
    
    echo "Removing unused networks..."
    docker network prune -f
    
    echo "Full system prune (remove dangling resources)..."
    docker system prune -a -f
    
    print_success "Docker cleanup complete"
}

clean_maven_cache() {
    print_header "Cleaning Maven Cache"
    
    if [ -d ~/.m2 ]; then
        echo "Removing ~/.m2 repository..."
        rm -rf ~/.m2/repository
        print_success "Maven cache cleared"
    else
        print_warning "~/.m2 directory not found"
    fi
}

install_all_tools() {
    print_header "Installing All Required Tools"
    
    echo "Updating package manager..."
    sudo apt-get update
    
    echo "Installing Java 17..."
    sudo apt-get install -y openjdk-17-jdk
    
    echo "Installing Maven..."
    sudo apt-get install -y maven
    
    echo "Installing Docker..."
    sudo apt-get install -y docker.io
    sudo usermod -aG docker $(whoami)
    
    echo "Installing Git..."
    sudo apt-get install -y git
    
    echo "Installing Terraform..."
    curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo apt-key add -
    sudo apt-add-repository "deb [arch=amd64] https://apt.releases.hashicorp.com $(lsb_release -cs) main"
    sudo apt-get update
    sudo apt-get install -y terraform
    
    echo "Installing Trivy..."
    sudo apt-get install -y trivy
    
    print_success "All tools installed. Note: You may need to restart the session for group changes to take effect"
}

generate_report() {
    print_header "Generating Full Diagnostic Report"
    
    REPORT_FILE="/tmp/pipeline-diagnostics-$(date +%s).txt"
    
    {
        echo "Pipeline Diagnostics Report"
        echo "Generated: $(date)"
        echo ""
        
        check_system_info
        check_disk_space
        check_java
        check_maven
        check_docker
        check_git
        check_terraform
        check_trivy
        check_permissions
        check_network
    } | tee "$REPORT_FILE"
    
    echo ""
    print_success "Report saved to: $REPORT_FILE"
}

# Menu
show_menu() {
    echo ""
    echo "Azure DevOps Pipeline Troubleshooting Tool"
    echo "=========================================="
    echo ""
    echo "1. Check all tools and configuration"
    echo "2. Check system information"
    echo "3. Check disk space"
    echo "4. Check Java installation"
    echo "5. Check Maven installation"
    echo "6. Check Docker installation"
    echo "7. Check Git installation"
    echo "8. Check Terraform installation"
    echo "9. Check Trivy installation"
    echo "10. Check file permissions"
    echo "11. Check network connectivity"
    echo "12. Clean Docker resources"
    echo "13. Clean Maven cache"
    echo "14. Install all required tools"
    echo "15. Generate full diagnostic report"
    echo "0. Exit"
    echo ""
}

# Main script
if [ $# -eq 0 ]; then
    # Interactive mode
    while true; do
        show_menu
        read -p "Select option [0-15]: " choice
        
        case $choice in
            1) check_system_info; check_disk_space; check_java; check_maven; check_docker; check_git; check_terraform; check_trivy; check_permissions; check_network ;;
            2) check_system_info ;;
            3) check_disk_space ;;
            4) check_java ;;
            5) check_maven ;;
            6) check_docker ;;
            7) check_git ;;
            8) check_terraform ;;
            9) check_trivy ;;
            10) check_permissions ;;
            11) check_network ;;
            12) clean_docker ;;
            13) clean_maven_cache ;;
            14) install_all_tools ;;
            15) generate_report ;;
            0) echo "Exiting..."; exit 0 ;;
            *) print_error "Invalid option. Please try again." ;;
        esac
        
        read -p "Press Enter to continue..."
    done
else
    # Command line mode
    case $1 in
        --all) check_system_info; check_disk_space; check_java; check_maven; check_docker; check_git; check_terraform; check_trivy; check_permissions; check_network ;;
        --system) check_system_info ;;
        --disk) check_disk_space ;;
        --java) check_java ;;
        --maven) check_maven ;;
        --docker) check_docker ;;
        --git) check_git ;;
        --terraform) check_terraform ;;
        --trivy) check_trivy ;;
        --permissions) check_permissions ;;
        --network) check_network ;;
        --clean-docker) clean_docker ;;
        --clean-maven) clean_maven_cache ;;
        --install) install_all_tools ;;
        --report) generate_report ;;
        --help) echo "Usage: $0 [--all|--system|--disk|--java|--maven|--docker|--git|--terraform|--trivy|--permissions|--network|--clean-docker|--clean-maven|--install|--report|--help]" ;;
        *) print_error "Unknown option: $1"; exit 1 ;;
    esac
fi
