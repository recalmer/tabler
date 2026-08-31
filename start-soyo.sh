#!/bin/bash

# Hermes & Obsidian auf Soyo - Startup Script
# Usage: ./start-soyo.sh [start|stop|restart|logs|status]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"
DOCKER_COMPOSE_FILE="$SCRIPT_DIR/docker-compose.yml"

# Functions
print_header() {
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}========================================${NC}"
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

check_dependencies() {
    print_header "Checking Dependencies"

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed"
        exit 1
    fi
    print_success "Docker is installed"

    # Check Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        print_error "Docker Compose is not installed"
        exit 1
    fi
    print_success "Docker Compose is installed"

    # Check .env file
    if [ ! -f "$ENV_FILE" ]; then
        print_warning ".env file not found"
        print_warning "Creating .env from .env.example..."
        if [ -f "$SCRIPT_DIR/.env.example" ]; then
            cp "$SCRIPT_DIR/.env.example" "$ENV_FILE"
            print_success ".env file created from template"
        else
            print_error ".env.example not found"
            exit 1
        fi
    else
        print_success ".env file exists"
    fi
}

check_ports() {
    print_header "Checking Ports"

    local ports=(80 443 3000 4000 5000)
    for port in "${ports[@]}"; do
        if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
            print_warning "Port $port is already in use"
        else
            print_success "Port $port is available"
        fi
    done
}

setup_ssl() {
    print_header "Setting up SSL Certificates"

    if [ ! -d "$SCRIPT_DIR/ssl" ]; then
        mkdir -p "$SCRIPT_DIR/ssl"
        print_success "SSL directory created"
    fi

    if [ ! -f "$SCRIPT_DIR/ssl/cert.pem" ] || [ ! -f "$SCRIPT_DIR/ssl/key.pem" ]; then
        print_warning "Generating self-signed SSL certificates..."
        openssl req -x509 -newkey rsa:4096 -nodes \
            -out "$SCRIPT_DIR/ssl/cert.pem" \
            -keyout "$SCRIPT_DIR/ssl/key.pem" \
            -days 365 \
            -subj "/CN=soyo.local"
        print_success "SSL certificates generated"
    else
        print_success "SSL certificates already exist"
    fi
}

start_services() {
    print_header "Starting Services"

    docker-compose -f "$DOCKER_COMPOSE_FILE" up -d

    print_success "Services are starting..."
    print_warning "Waiting for services to be ready..."

    sleep 5

    # Check if services are running
    if docker-compose -f "$DOCKER_COMPOSE_FILE" ps | grep -q "Up"; then
        print_success "Services are running"

        # Print status
        echo -e "\n${GREEN}Service Status:${NC}"
        docker-compose -f "$DOCKER_COMPOSE_FILE" ps

        # Print important URLs
        echo -e "\n${GREEN}Access Points:${NC}"
        echo "  Hermes:   http://localhost:3000"
        echo "  Obsidian: http://localhost:4000"
        echo "  Soyo:     http://localhost:5000"
        echo "  Proxy:    https://soyo.local"

        echo -e "\n${YELLOW}Next Steps:${NC}"
        echo "  1. Update your /etc/hosts file:"
        echo "     sudo echo '127.0.0.1 soyo.local' >> /etc/hosts"
        echo "  2. View logs: ./start-soyo.sh logs"
        echo "  3. Check health: curl http://localhost:5000/health"
    else
        print_error "Services failed to start"
        docker-compose -f "$DOCKER_COMPOSE_FILE" logs
        exit 1
    fi
}

stop_services() {
    print_header "Stopping Services"

    docker-compose -f "$DOCKER_COMPOSE_FILE" down
    print_success "Services stopped"
}

restart_services() {
    stop_services
    sleep 2
    start_services
}

show_logs() {
    docker-compose -f "$DOCKER_COMPOSE_FILE" logs -f "$@"
}

show_status() {
    print_header "Service Status"

    docker-compose -f "$DOCKER_COMPOSE_FILE" ps

    echo -e "\n${GREEN}Health Checks:${NC}"

    # Check Hermes
    if curl -s http://localhost:3000/health > /dev/null 2>&1; then
        print_success "Hermes is healthy"
    else
        print_error "Hermes is not responding"
    fi

    # Check Obsidian
    if curl -s http://localhost:4000/health > /dev/null 2>&1; then
        print_success "Obsidian is healthy"
    else
        print_error "Obsidian is not responding"
    fi

    # Check Soyo
    if curl -s http://localhost:5000/health > /dev/null 2>&1; then
        print_success "Soyo is healthy"
    else
        print_error "Soyo is not responding"
    fi
}

# Main script
main() {
    local command="${1:-start}"

    case "$command" in
        start)
            check_dependencies
            check_ports
            setup_ssl
            start_services
            ;;
        stop)
            stop_services
            ;;
        restart)
            restart_services
            ;;
        logs)
            show_logs "${@:2}"
            ;;
        status)
            show_status
            ;;
        *)
            echo "Usage: $0 {start|stop|restart|logs|status}"
            echo ""
            echo "Commands:"
            echo "  start              - Start all services"
            echo "  stop               - Stop all services"
            echo "  restart            - Restart all services"
            echo "  logs [service]     - Show logs (optional: hermes, obsidian, soyo, nginx)"
            echo "  status             - Show services status and health"
            exit 1
            ;;
    esac
}

main "$@"
