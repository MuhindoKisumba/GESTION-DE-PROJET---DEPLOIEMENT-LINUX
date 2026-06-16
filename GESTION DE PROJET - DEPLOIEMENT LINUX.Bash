#!/bin/bash
###############################################################################
#                                                                             #
#                  GESTION DE PROJET - DEPLOIEMENT LINUX                      #
#                                                                             #
# Auteur      : Administration Système                                        #
# Version     : 1.0                                                           #
# Compatibilité : Ubuntu 22.04+, Debian 12+, Rocky Linux 9+, AlmaLinux 9+    #
#                                                                             #
# OBJECTIF :                                                                  #
# Déployer automatiquement un environnement complet :                         #
#   - Docker                                                                   #
#   - Docker Compose                                                           #
#   - PostgreSQL                                                               #
#   - PgAdmin                                                                   #
#   - API Python (FastAPI)                                                     #
#   - Grafana                                                                  #
#   - Sauvegardes PostgreSQL                                                   #
#   - Journalisation                                                           #
#                                                                             #
# EXECUTION :                                                                  #
# chmod +x deploy.sh                                                           #
# sudo ./deploy.sh                                                             #
#                                                                             #
###############################################################################

###############################################################################
# 1. CONFIGURATION GENERALE
###############################################################################

PROJECT_NAME="gestion-projet"

PROJECT_DIR="/opt/${PROJECT_NAME}"

DATABASE_NAME="gestion_projet"
DATABASE_USER="admin"
DATABASE_PASSWORD="admin123"

LOG_DIR="${PROJECT_DIR}/logs"
BACKUP_DIR="${PROJECT_DIR}/backups"

DATE=$(date +"%Y%m%d_%H%M%S")

LOG_FILE="${LOG_DIR}/deployment_${DATE}.log"

###############################################################################
# 2. FONCTION DE JOURNALISATION
###############################################################################

log() {

    local LEVEL="$1"
    local MESSAGE="$2"

    local TIMESTAMP
    TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")

    echo "[$TIMESTAMP] [$LEVEL] $MESSAGE"

    echo "[$TIMESTAMP] [$LEVEL] $MESSAGE" >> "$LOG_FILE"
}

###############################################################################
# 3. VERIFICATION DES PRIVILEGES ROOT
###############################################################################

check_root() {

    if [ "$EUID" -ne 0 ]; then

        echo "Ce script doit être exécuté en root."

        exit 1
    fi
}

###############################################################################
# 4. CREATION DE L'ARBORESCENCE
###############################################################################

create_directories() {

    log "INFO" "Création de l'arborescence..."

    mkdir -p "$PROJECT_DIR"
    mkdir -p "$LOG_DIR"
    mkdir -p "$BACKUP_DIR"
    mkdir -p "$PROJECT_DIR/database"
    mkdir -p "$PROJECT_DIR/api"
    mkdir -p "$PROJECT_DIR/grafana"

    log "INFO" "Arborescence créée."
}

###############################################################################
# 5. DETECTION DE LA DISTRIBUTION
###############################################################################

detect_distribution() {

    if [ -f /etc/os-release ]; then

        . /etc/os-release

        DISTRO="$ID"

        log "INFO" "Distribution détectée : $DISTRO"
    else

        log "ERROR" "Impossible de détecter la distribution."

        exit 1
    fi
}

###############################################################################
# 6. INSTALLATION DE DOCKER
###############################################################################

install_docker() {

    log "INFO" "Vérification de Docker..."

    if command -v docker >/dev/null 2>&1; then

        log "INFO" "Docker déjà installé."

        return
    fi

    log "INFO" "Installation de Docker..."

    curl -fsSL https://get.docker.com | bash

    systemctl enable docker
    systemctl start docker

    log "INFO" "Docker installé."
}

###############################################################################
# 7. INSTALLATION DE DOCKER COMPOSE
###############################################################################

install_docker_compose() {

    log "INFO" "Vérification Docker Compose..."

    if docker compose version >/dev/null 2>&1; then

        log "INFO" "Docker Compose disponible."

        return
    fi

    log "WARNING" "Docker Compose absent."

    log "INFO" "Mise à jour recommandée de Docker."
}

###############################################################################
# 8. VERIFICATION DU FICHIER COMPOSE
###############################################################################

check_compose_file() {

    local COMPOSE_FILE="${PROJECT_DIR}/docker-compose.yml"

    if [ ! -f "$COMPOSE_FILE" ]; then

        log "ERROR" "docker-compose.yml introuvable."

        log "ERROR" "Chemin attendu : $COMPOSE_FILE"

        exit 1
    fi

    log "INFO" "docker-compose.yml trouvé."
}

###############################################################################
# 9. DEMARRAGE DE L'INFRASTRUCTURE
###############################################################################

start_infrastructure() {

    log "INFO" "Démarrage de l'infrastructure..."

    cd "$PROJECT_DIR" || exit 1

    docker compose up -d

    if [ $? -eq 0 ]; then

        log "INFO" "Infrastructure démarrée."
    else

        log "ERROR" "Erreur lors du démarrage."
    fi
}

###############################################################################
# 10. ARRET DE L'INFRASTRUCTURE
###############################################################################

stop_infrastructure() {

    log "INFO" "Arrêt de l'infrastructure..."

    cd "$PROJECT_DIR" || exit 1

    docker compose down

    log "INFO" "Infrastructure arrêtée."
}

###############################################################################
# 11. ETAT DES CONTENEURS
###############################################################################

show_containers() {

    log "INFO" "Liste des conteneurs..."

    docker ps -a
}

###############################################################################
# 12. TEST DE CONNECTIVITE POSTGRESQL
###############################################################################

test_postgresql() {

    log "INFO" "Test PostgreSQL..."

    docker exec \
        postgres_gestion_projet \
        psql \
        -U "$DATABASE_USER" \
        -d "$DATABASE_NAME" \
        -c "SELECT version();"

    if [ $? -eq 0 ]; then

        log "INFO" "PostgreSQL opérationnel."
    else

        log "ERROR" "PostgreSQL inaccessible."
    fi
}

###############################################################################
# 13. SAUVEGARDE DE LA BASE
###############################################################################

backup_database() {

    local BACKUP_FILE

    BACKUP_FILE="${BACKUP_DIR}/${DATABASE_NAME}_${DATE}.sql"

    log "INFO" "Début sauvegarde..."

    docker exec \
        postgres_gestion_projet \
        pg_dump \
        -U "$DATABASE_USER" \
        "$DATABASE_NAME" \
        > "$BACKUP_FILE"

    if [ -f "$BACKUP_FILE" ]; then

        log "INFO" "Sauvegarde créée :"

        log "INFO" "$BACKUP_FILE"
    else

        log "ERROR" "Echec sauvegarde."
    fi
}

###############################################################################
# 14. RESTAURATION D'UNE SAUVEGARDE
###############################################################################

restore_database() {

    local BACKUP_FILE="$1"

    if [ ! -f "$BACKUP_FILE" ]; then

        log "ERROR" "Fichier introuvable."

        return 1
    fi

    log "INFO" "Restauration en cours..."

    cat "$BACKUP_FILE" | docker exec -i \
        postgres_gestion_projet \
        psql \
        -U "$DATABASE_USER" \
        -d "$DATABASE_NAME"

    log "INFO" "Restauration terminée."
}

###############################################################################
# 15. SURVEILLANCE DES CONTENEURS
###############################################################################

watch_containers() {

    log "INFO" "Surveillance Docker..."

    docker stats
}

###############################################################################
# 16. NETTOYAGE DOCKER
###############################################################################

clean_docker() {

    log "WARNING" "Nettoyage Docker..."

    docker system prune -af

    log "INFO" "Nettoyage terminé."
}

###############################################################################
# 17. AFFICHAGE DES SERVICES
###############################################################################

show_services() {

    echo ""
    echo "============================================================"
    echo "SERVICES DISPONIBLES"
    echo "============================================================"
    echo ""
    echo "PostgreSQL : localhost:5432"
    echo "PgAdmin    : http://localhost:8080"
    echo "Grafana    : http://localhost:3000"
    echo "API FastAPI: http://localhost:8000"
    echo ""
    echo "Base       : ${DATABASE_NAME}"
    echo "Utilisateur: ${DATABASE_USER}"
    echo ""
}

###############################################################################
# 18. EXECUTION PRINCIPALE
###############################################################################

main() {

    check_root

    mkdir -p "$LOG_DIR"

    touch "$LOG_FILE"

    log "INFO" "Début du déploiement."

    detect_distribution

    create_directories

    install_docker

    install_docker_compose

    check_compose_file

    start_infrastructure

    sleep 15

    show_containers

    test_postgresql

    show_services

    log "INFO" "Déploiement terminé avec succès."
}

###############################################################################
# 19. POINT D'ENTREE
###############################################################################

main "$@"

###############################################################################
# COMMANDES DISPONIBLES APRES DEPLOIEMENT
#
# backup_database
# restore_database /opt/gestion-projet/backups/fichier.sql
# show_containers
# test_postgresql
# watch_containers
# stop_infrastructure
# clean_docker
#
###############################################################################