#!/bin/bash

# =============================================================================
# SCRIPT DE CONFIGURAÇÃO VSFTPD PARA CENTOS 10
# Sistema: CentOS 10 (sem GUI)
# Objetivo: Instalar e configurar VSFTPD com utilizadores e certificados
# Autor: Script adaptado para principiantes
# =============================================================================

LOG_FILE="/var/log/config_ftp.log"

# =============================================================================
# DECLARAÇÃO DE VARIÁVEIS
# =============================================================================
OPC=0
USERFTP=""
USERPWFTP=""
resposta=""
VERIFY=""
FTP_XML="/etc/firewalld/services/ftp.xml"
CERT_PATH="/etc/pki/tls/certs/vsftpd.pem"
CERT_KEY_PATH="/etc/ssl/private/vsftpd.pem"

# Informações para certificado self-signed (podem ser alteradas)
COUNTRY="PT"
STATE="Lx"
CITY="Lisboa"
COMPANY="ATEC"
DEPARTMENT="GRSI"
CN="ATEC-FTPSVR"

# Configurações de segurança
MAX_RETRIES=5
BAN_TIME=600
FIND_TIME=600

# =============================================================================
# FUNÇÕES AUXILIARES
# =============================================================================

# Função para inserir logs (registra todas as ações no ficheiro de log)
log_msg() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Função para verificar se o comando anterior foi executado com sucesso
check_success() {
    if [ $? -eq 0 ]; then
        log_msg "SUCCESS: $1"
    else
        log_msg "ERROR: $1"
        exit 1
    fi
}

# Função para verificar se o sistema é CentOS 10 Stream
check_centos() {
    if [ ! -f /etc/centos-release ] && [ ! -f /etc/redhat-release ]; then
        log_msg "ERROR: Este script é apenas para CentOS"
        echo "ERRO: Este script só funciona em sistemas CentOS!"
        exit 1
    fi
    
    # Verificar se é CentOS 10 Stream
    if grep -q "CentOS Stream" /etc/centos-release 2>/dev/null || grep -q "CentOS Stream" /etc/redhat-release 2>/dev/null; then
        log_msg "INFO: Sistema CentOS Stream detectado"
    elif grep -q "CentOS Linux 10" /etc/centos-release 2>/dev/null || grep -q "CentOS Linux 10" /etc/redhat-release 2>/dev/null; then
        log_msg "INFO: Sistema CentOS 10 detectado"
    else
        log_msg "WARNING: Sistema CentOS detectado mas versão pode não ser 10"
        echo "AVISO: Este script foi desenvolvido para CentOS 10 Stream"
    fi
}

# =============================================================================
# INÍCIO DO SCRIPT
# =============================================================================

log_msg "=== Iniciando configuração do servidor FTP ==="

# Verificar se o sistema é CentOS
check_centos

# Menu principal do script
echo -e "\n\n+========================================================+"
echo -e "|           CONFIGURAÇÃO VSFTPD PARA CENTOS 10          |"
echo -e "+========================================================+"
echo -e "| Escolha uma opção:                                     |"
echo -e "|                                                         |"
echo -e "| 1) Atualizar sistema (Update e Upgrade)               |"
echo -e "| 2) Adicionar utilizador FTP                            |"
echo -e "| 3) Instalar VSFTPD                                     |"
echo -e "| 4) Configurar VSFTPD                                   |"
echo -e "| 5) Configurar firewall (portas FTP)                   |"
echo -e "| 6) Configurar TLS/FTPS (certificados)                 |"
echo -e "| 7) Configurar FTPS (FTP sobre SSL/TLS)               |"
echo -e "+========================================================+"
echo -e "\nDigite o número da opção desejada:"
read OPC

# PROCESSAMENTO DAS OPÇÕES
# 

case $OPC in
    1) # Atualizar sistema (Update e Upgrade)
        echo -e "\n=== ATUALIZANDO SISTEMA ==="
        log_msg "INFO: Atualização do sistema"
        
        echo "A atualizar lista de pacotes..."
        dnf update -y
        check_success "Lista de pacotes atualizada"
        
        echo "A fazer upgrade dos pacotes..."
        dnf upgrade -y
        check_success "Sistema atualizado com sucesso"
        
        echo -e "\n✓ Sistema atualizado com sucesso!"
        
        # Loop para repetir pergunta até obter resposta válida
        while true; do
            read -p "Deseja continuar com a instalação do VSFTPD? (Sim|Não) [padrão: Sim]: " resposta
            
            # Se input vazio, considerar como "Sim"
            if [[ -z "$resposta" ]]; then
                resposta="Sim"
            fi
            
            # Verificar resposta
            if [[ $resposta == "Não" || $resposta == "não" || $resposta == "No" || $resposta == "no" || $resposta == "N" || $resposta == "n" ]]; then
                # Utilizador escolheu "Não" - terminar script
                log_msg "INFO: Utilizador cancelou a continuação para opção 2"
                echo "Script finalizado. Execute novamente para continuar."
                exit 0
            else
                # Qualquer outra resposta é considerada "Sim" - continuar
                log_msg "INFO: Utilizador confirmou continuação para opção 2"
                break
            fi
        done
        
        # Se chegou aqui, utilizador escolheu "Sim" - continuar para opção 2
        log_msg "INFO: Continuando automaticamente para opção 2"
        echo "Continuar para criação de utilizadores..."
        ;;&
        
    2) # Adicionar utilizador FTP
        echo -e "\n=== ADICIONAR UTILIZADOR FTP ==="
        log_msg "INFO: Introdução de utilizadores no serviço de FTP"
        
        echo "Este processo irá:"
        echo "Criar um novo utilizador do sistema"
        echo "Configurar pastas de upload e download"
        echo "Definir permissões de segurança"
        echo -e "Adicionar o utilizador à lista do VSFTPD\n"
        
        resposta="continuar"
        while [[ $resposta != "sair" && $resposta != "Sair" && $resposta != "s" && $resposta != "S" ]]; do
            echo -e "\n--- Novo Utilizador FTP ---"
            echo "Insira o nome do utilizador (para sair insira 'sair'):"
            read USERFTP
            
            # Verificar se o utilizador quer sair
            if [[ $USERFTP == "sair" || $USERFTP == "Sair" || $USERFTP == "s" || $USERFTP == "S" ]]; then
                break
            fi
            
            # Verificar se utilizador já existe
            if id "$USERFTP" &>/dev/null; then
                log_msg "Aviso: Utilizador $USERFTP já existe"
                echo "✗ Utilizador '$USERFTP' já existe no sistema!"
                echo "Escolha outro nome ou digite 'sair' para terminar."
                continue
            fi
            
            # Validar nome do utilizador (apenas letras, números e underscore)
            if [[ ! $USERFTP =~ ^[a-zA-Z0-9_]+$ ]]; then
                echo "Nome de utilizador inválido! Use apenas letras, números e underscore (_)"
                continue
            fi
            
            echo "Nome do utilizador: $USERFTP"
            
            # Loop para repetir pergunta até obter resposta válida
            while true; do
                read -p "Confirma a criação deste utilizador? (Sim|Não): " VERIFY
                
                # Verificar resposta
                if [[ $VERIFY == "Não" || $VERIFY == "não" || $VERIFY == "No" || $VERIFY == "no" || $VERIFY == "N" || $VERIFY == "n" ]]; then
                    # Utilizador escolheu "Não" - cancelar criação
                    log_msg "INFO: Criação de utilizador $USERFTP cancelada"
                    echo "Criação de utilizador cancelada."
                    break 2  # Sai do loop interno e do while principal
                elif [[ $VERIFY == "Sim" || $VERIFY == "sim" || $VERIFY == "S" || $VERIFY == "s" || $VERIFY == "Yes" || $VERIFY == "yes" || $VERIFY == "Y" || $VERIFY == "y" ]]; then
                    # Utilizador escolheu "Sim" - confirmar criação
                    break
                else
                    # Resposta inválida - repetir pergunta
                    echo "Resposta inválida! Digite 'Sim' para confirmar ou 'Não' para cancelar."
                fi
            done
            
            # Se chegou aqui, utilizador confirmou
            if [[ $VERIFY == "Sim" || $VERIFY == "sim" || $VERIFY == "S" || $VERIFY == "s" || $VERIFY == "Yes" || $VERIFY == "yes" || $VERIFY == "Y" || $VERIFY == "y" ]]; then
                echo "A criar utilizador $USERFTP..."
                
                # Criar utilizador do sistema
                if useradd -m -d /home/$USERFTP -s /bin/bash $USERFTP; then
                    log_msg "SUCCESS: Utilizador $USERFTP criado no sistema"
                    echo "Utilizador criado com sucesso!"
                    
                    # Criar estrutura de pastas
                    echo "A criar estrutura de pastas"
                    mkdir -p /home/$USERFTP/upload /home/$USERFTP/download
                    log_msg "INFO: Estrutura de pastas criada para $USERFTP"
                    
                    # Configurar permissões de segurança
                    echo "A configurar permissões de segurança..."
                    # upload: 750 (rwxr-x---) - utilizador pode ler/escrever, grupo pode ler
                    chmod 750 /home/$USERFTP/upload
                    chown $USERFTP:$USERFTP /home/$USERFTP/upload
                    log_msg "INFO: Permissões configuradas para pasta upload (750) - $USERFTP"
                    
                    # download: 550 (r-xr-x---) - utilizador pode ler, grupo pode ler
                    chmod 550 /home/$USERFTP/download
                    chown $USERFTP:$USERFTP /home/$USERFTP/download
                    log_msg "INFO: Permissões configuradas para pasta download (550) - $USERFTP"
                    
                    # Criar link simbólico para acesso aos ficheiros enviados
                    ln -s /home/$USERFTP/upload /home/$USERFTP/download/uploaded_files
                    chown -h $USERFTP:$USERFTP /home/$USERFTP/download/uploaded_files
                    log_msg "SUCCESS: Link simbólico criado: /home/$USERFTP/download/uploaded_files -> /home/$USERFTP/upload"
                    
                    # Configurar permissões do diretório home (baseadas no script funcionando)
                    chmod 755 /home/$USERFTP
                    chown $USERFTP:$USERFTP /home/$USERFTP
                    log_msg "INFO: Permissões do diretório home configuradas (500) - $USERFTP"
                    
                    log_msg "SUCCESSO: Estrutura de pastas criada com permissões configuradas"
                    echo "Pastas criadas com permissões de segurança"
                    
                    # Definir password
                    echo "Definindo password para $USERFTP..."
                    read -sp "Digite a password para $USERFTP: " USERPWFTP
                    echo ""
                    
                    if echo "$USERPWFTP" | passwd --stdin $USERFTP; then
                        log_msg "SUCCESSO: Password definida para $USERFTP"
                        echo "Password definida com sucesso!"
                        
                        # Adicionar utilizador à lista do VSFTPD
                        echo "Adicionando utilizador à lista do VSFTPD..."
                        echo "$USERFTP" >> /etc/vsftpd/user_list
                        log_msg "SUCCESSO: Utilizador $USERFTP adicionado à lista do VSFTPD"
                        echo "Utilizador adicionado ao serviço de VSFTPD"
                        
                        # Reiniciar VSFTPD para aplicar mudanças
                        systemctl restart vsftpd
                        log_msg "SUCCESS: VSFTPD reiniciado com nova configuração"
                        
                        echo -e "\nUtilizador '$USERFTP' criado com sucesso!"
                        echo "Estrutura de pastas:"
                        echo "  /home/$USERFTP/upload/     - Para envio de ficheiros"
                        echo "  /home/$USERFTP/download/   - Para descarga de ficheiros"
                        echo "  /home/$USERFTP/download/uploaded_files/ - Link para ficheiros enviados"
                    else
                        log_msg "ERROR: Falha ao definir password para $USERFTP"
                        echo "Erro ao definir password!"
                    fi
                else
                    log_msg "ERROR: Falha ao criar utilizador $USERFTP"
                    echo "Erro ao criar utilizador!"
                fi
            else
                log_msg "INFO: Criação de utilizador $USERFTP cancelada"
                echo "Criação de utilizador cancelada."
            fi
            
            echo ""
            read -p "Deseja adicionar outro utilizador? (continuar|sair): " resposta
        done
        
        echo -e "\nProcesso de adição de utilizadores concluído!"
        log_msg "INFO: Fim da adição de utilizadores FTP"
        
        # Verificar e adicionar /sbin/nologin ao /etc/shells se necessário
        if ! grep -Fxq "/sbin/nologin" /etc/shells; then
          echo "[INFO] A adicionar /sbin/nologin ao /etc/shells..."
          echo "/sbin/nologin" >> /etc/shells
        else
          echo "[OK] /sbin/nologin já está listado em /etc/shells."
        fi
        ;;
        
    3) # Instalar VSFTPD
        echo -e "\n=== INSTALANDO VSFTPD ==="
        log_msg "INFO: Iniciando instalação do VSFTPD"
        
        echo "A instalar pacote VSFTPD..."
        if dnf install vsftpd -y; then
            # Verificar se já existe backup antes de criar um novo
            if [ ! -f /etc/vsftpd/vsftpd.conf.backup ]; then
                cp /etc/vsftpd/vsftpd.conf /etc/vsftpd/vsftpd.conf.backup
                log_msg "SUCCESSO: Backup da configuração original criado"
            else
                log_msg "INFO: Backup já existe, mantendo o backup anterior"
            fi
            log_msg "SUCCESSO: Pacote VSFTPD instalado com sucesso"
            echo "VSFTPD instalado com sucesso!"
        else
            log_msg "ERROR: Falha ao instalar pacote VSFTPD"
            echo "✗ Erro ao instalar VSFTPD!"
            exit 1
        fi
        
        echo -e "\nVSFTPD instalado com sucesso!"
        log_msg "SUCCESS: Instalação do VSFTPD concluída"
        ;;
        
    4) # Configurar VSFTPD
        echo -e "\n=== CONFIGURAR VSFTPD ==="
        log_msg "INFO: Iniciando configuração do VSFTPD"
        
        # Verificar se VSFTPD está instalado
        if ! rpm -q vsftpd &>/dev/null; then
            echo "VSFTPD não está instalado. Execute primeiro a opção 3."
            log_msg "ERROR: VSFTPD não está instalado"
            exit 1
        fi
        
        # Parar VSFTPD se estiver rodando para aplicar configurações
        if systemctl is-active --quiet vsftpd; then
            echo "Parando VSFTPD para aplicar configurações..."
            systemctl stop vsftpd
            log_msg "INFO: VSFTPD parado para reconfiguração"
        fi
        
        echo "A configurar VSFTPD..."
        log_msg "INFO: Aplicando configurações básicas do VSFTPD"
        
        # Substituir o ficheiro vsftpd.conf com as configurações corretas
        cat > /etc/vsftpd/vsftpd.conf << 'EOF'
# =============================================================================
# CONFIGURAÇÕES DE SEGURANÇA BÁSICAS
# =============================================================================

# Desativar modo anônimo
anonymous_enable=NO

# Acesso local ativo
local_enable=YES
write_enable=YES

# chroot_local_user=YES (causa problemas de conexão ECONNREFUSED)
# allow_writeable_chroot=YES
#
# Define a máscara de permissões para arquivos criados (022 = rwxr-xr-x)
local_umask=022

# Ativa mensagens de diretório
dirmessage_enable=YES
ftpd_banner=Bem vindo ao Server FTP

# Logs
xferlog_enable=YES
xferlog_file=/var/log/xferlog
log_ftp_protocol=YES

# Portas - CONFIGURAÇÃO BÁSICA
connect_from_port_20=YES
ftp_data_port=20
listen_port=21

# Portas passivas
pasv_enable=YES
pasv_max_port=40100
pasv_min_port=40000

# Limites
max_clients=10
idle_session_timeout=600
data_connection_timeout=120

# Lista de users permitidos
pam_service_name=vsftpd
userlist_enable=YES
userlist_file=/etc/vsftpd/user_list
userlist_deny=NO

# Configurações adicionais
use_localtime=YES
local_umask=022
EOF
        
        check_success "Configurações aplicadas ao VSFTPD"
        
        # Verificar e adicionar /sbin/nologin ao /etc/shells
        if ! grep -Fxq "/sbin/nologin" /etc/shells; then
            echo "Adicionando /sbin/nologin ao /etc/shells..."
            echo "/sbin/nologin" >> /etc/shells
            log_msg "INFO: /sbin/nologin adicionado ao /etc/shells"
        else
            echo "/sbin/nologin já está em /etc/shells"
        fi
        
        # Configurar SELinux
        if command -v setsebool &> /dev/null; then
            echo "Configurando SELinux..."
            setsebool -P ftp_home_dir on
            setsebool -P allow_ftpd_full_access on
            log_msg "INFO: SELinux configurado"
        fi
        
        # Iniciar e ativar o serviço
        echo "Iniciando serviço VSFTPD..."
        log_msg "INFO: Iniciando serviço VSFTPD"
        systemctl enable vsftpd
        systemctl start vsftpd
        check_success "Serviço VSFTPD iniciado!"
        
        # Verificar se está funcionando
        if systemctl is-active --quiet vsftpd; then
            echo "VSFTPD iniciado com sucesso"
            log_msg "SUCCESS: VSFTPD configurado e iniciado"
            
            # Verificar se está escutando na porta 21
            sleep 2
            if netstat -tlnp | grep ":21 " | grep vsftpd >/dev/null; then
                echo "VSFTPD está escutando na porta 21"
                log_msg "SUCCESS: VSFTPD escutando na porta 21"
            else
                echo "VSFTPD pode não estar escutando na porta 21"
                log_msg "WARNING: VSFTPD pode não estar escutando na porta 21"
            fi
        else
            echo "Erro ao iniciar VSFTPD"
            log_msg "ERROR: Falha ao iniciar VSFTPD"
            echo "Verificando logs..."
            journalctl -u vsftpd --no-pager -n 10
            exit 1
        fi
        
        echo -e "\nVSFTPD configurado com sucesso!"
        log_msg "SUCCESS: Configuração do VSFTPD concluída"
        
        echo ""
        echo "PRÓXIMOS PASSOS RECOMENDADOS:"
        echo "1. Execute a opção 5 para configurar o firewall"
        echo "2. Teste a conexão com: ftp localhost"
        echo "3. Para TLS/FTPS, execute as opções 6 ou 7"
        ;;
        
    5) # Configurar firewall com portas FTP
        echo -e "\n=== CONFIGURAR FIREWALL ==="
        log_msg "INFO: Iniciando configuração do firewall para FTP"
        
        # Verificar se VSFTPD está configurado
        if ! systemctl is-active --quiet vsftpd 2>/dev/null; then
            echo "VSFTPD não está configurado ou ativo. Execute primeiro a opção 4."
            log_msg "ERROR: VSFTPD não está configurado"
            exit 1
        fi
        
        echo "Configurando firewall com portas"
        log_msg "INFO: Aplicando configurações de firewall"
        
        # Remover configurações antigas se existirem
        firewall-cmd --permanent --remove-service=ftp 2>/dev/null
        firewall-cmd --permanent --remove-port=20/tcp 2>/dev/null
        firewall-cmd --permanent --remove-port=21/tcp 2>/dev/null
        firewall-cmd --permanent --remove-port=40000-40100/tcp 2>/dev/null
        
        # Aplicar configurações corretas
        firewall-cmd --permanent --add-service=ftp
        firewall-cmd --permanent --add-port=20/tcp
        firewall-cmd --permanent --add-port=21/tcp
        firewall-cmd --permanent --add-port=40000-40100/tcp
        firewall-cmd --reload
        
        check_success "Firewall configurado com portas FTP (20, 21, 40000-40100)"
        log_msg "SUCCESS: Firewall configurado com todas as portas necessárias"
        
        echo "Portas configuradas:"
        echo "  - Porta 20 (FTP Data)"
        echo "  - Porta 21 (FTP Control)"
        echo "  - Portas 40000-40100 (FTP Passive)"
        
        # Verificar conectividade após configurar firewall
        echo ""
        echo "Verificando conectividade..."
        if timeout 5 bash -c "</dev/tcp/localhost/21" 2>/dev/null; then
            echo "Porta 21 acessível localmente"
            log_msg "SUCCESS: Porta 21 acessível após configuração do firewall"
        else
            echo "Porta 21 pode não estar acessível"
            log_msg "WARNING: Porta 21 pode não estar acessível"
        fi
        ;;
        
    6) # Configurar TLS/FTPS (certificados)
        echo -e "\n=== CONFIGURAR TLS/FTPS (CERTIFICADOS) ==="
        log_msg "INFO: A iniciar configuração de TLS/FTPS"
        
        # Verificar se VSFTPD está instalado
        if ! systemctl is-active --quiet vsftpd 2>/dev/null; then
            echo "VSFTPD não está instalado ou ativo. Execute primeiro as opções 3 e 4."
            log_msg "ERROR: VSFTPD não está instalado"
            exit 1
        fi
        
        # Verificar se OpenSSL está instalado
        if ! command -v openssl &> /dev/null; then
            echo "OpenSSL não encontrado. A instalar..."
            dnf install openssl -y
            check_success "OpenSSL instalado"
        fi
        
        # Gerar certificado auto-assinado
        echo "Gerar certificado self-signed"
        log_msg "INFO: Gerando certificado auto-assinado TLS"
        
        # Criar diretórios se não existirem
        mkdir -p /etc/pki/tls/certs
        mkdir -p /etc/ssl/private
        
        # Usar RSA 2048 bits (mais compatível que EC)
        openssl req -x509 -nodes -newkey rsa:2048 \
            -keyout "$CERT_KEY_PATH" -out "$CERT_PATH" -days 365 \
            -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$COMPANY/OU=$DEPARTMENT/CN=$CN"
        
        check_success "Certificado TLS gerado em $CERT_PATH"
        echo "Certificado criado com sucesso!"
        
        # Configurar permissões dos certificados
        chmod 644 "$CERT_PATH"
        chmod 600 "$CERT_KEY_PATH"
        log_msg "INFO: Permissões dos certificados configuradas"
        
        # Adicionar configurações TLS ao vsftpd.conf
        echo "Configurando VSFTPD para usar TLS..."
        log_msg "INFO: Aplicando configurações TLS ao VSFTPD"
        
        cat >> /etc/vsftpd/vsftpd.conf << 'EOF'

# =============================================================================
# CONFIGURAÇÕES TLS/FTPS
# =============================================================================
# Ativa SSL/TLS
ssl_enable=YES

# Força SSL para transferências de dados
force_local_data_ssl=YES

# Força SSL para autenticação
force_local_logins_ssl=YES

# Ficheiros do certificado
rsa_cert_file=/etc/pki/tls/certs/vsftpd.pem
rsa_private_key_file=/etc/ssl/private/vsftpd.pem

# Versões TLS suportadas
ssl_tlsv1=YES

# Configurações adicionais de segurança
ssl_sslv2=NO
ssl_sslv3=NO
require_ssl_reuse=NO
EOF
        
        check_success "Configurações TLS aplicadas ao VSFTPD"
        echo "Configurações TLS aplicadas!"
        
        # Reiniciar serviço VSFTPD
        systemctl restart vsftpd
        check_success "Serviço VSFTPD reiniciado com TLS"
        echo "VSFTPD reiniciado com sucesso!"
        
        # Adicionar porta FTPS (990) ao firewall
        firewall-cmd --add-port=990/tcp --permanent
        firewall-cmd --reload
        check_success "Porta FTPS (990) adicionada ao firewall"
        echo "Firewall configurado para FTPS!"
        
        echo -e "\nConfiguração TLS/FTPS concluída com sucesso!"
        log_msg "SUCCESS: Configuração TLS/FTPS concluída com sucesso"
        ;;
        
    7) # Configurar FTPS (FTP sobre SSL/TLS)
        echo -e "\n=== CONFIGURAR FTPS (FTP SOBRE SSL/TLS) ==="
        log_msg "INFO: A iniciar configuração de FTPS"
        
        # Verificar se VSFTPD está instalado
        if ! systemctl is-active --quiet vsftpd 2>/dev/null; then
            echo "VSFTPD não está instalado ou ativo. Execute primeiro as opções 3 e 4."
            log_msg "ERROR: VSFTPD não está instalado"
            exit 1
        fi
        
        # Verificar se OpenSSL está instalado
        if ! command -v openssl &> /dev/null; then
            echo "OpenSSL não encontrado. A instalar..."
            dnf install openssl -y
            check_success "OpenSSL instalado"
        fi
        
        echo "=== INFORMAÇÕES DO CERTIFICADO ==="
        echo "Deseja usar as informações pré-definidas para o certificado?"
        echo "País: $COUNTRY"
        echo "Estado: $STATE" 
        echo "Cidade: $CITY"
        echo "Empresa: $COMPANY"
        echo "Departamento: $DEPARTMENT"
        echo "Nome do Servidor: $CN"
        
        # Loop para repetir pergunta até obter resposta válida
        while true; do
            read -p "Usar informações pré-definidas? (Sim|Não) [padrão: Sim]: " SELFSIGNED
            SELFSIGNED=${SELFSIGNED:-"Sim"}
            
            # Verificar resposta
            if [[ $SELFSIGNED == "Não" || $SELFSIGNED == "não" || $SELFSIGNED == "No" || $SELFSIGNED == "no" || $SELFSIGNED == "N" || $SELFSIGNED == "n" ]]; then
                # Utilizador escolheu "Não" - personalizar informações
                log_msg "INFO: Informações do certificado personalizadas pelo utilizador"
                break
            elif [[ $SELFSIGNED == "Sim" || $SELFSIGNED == "sim" || $SELFSIGNED == "S" || $SELFSIGNED == "s" || $SELFSIGNED == "Yes" || $SELFSIGNED == "yes" || $SELFSIGNED == "Y" || $SELFSIGNED == "y" ]]; then
                # Utilizador escolheu "Sim" - usar informações pré-definidas
                log_msg "INFO: Usando informações pré-definidas do certificado"
                break
            else
                # Resposta inválida - repetir pergunta
                echo "Resposta inválida! Digite 'Sim' para usar informações pré-definidas ou 'Não' para personalizar."
            fi
        done
        
        if [[ $SELFSIGNED == "Não" || $SELFSIGNED == "não" || $SELFSIGNED == "No" || $SELFSIGNED == "no" || $SELFSIGNED == "N" || $SELFSIGNED == "n" ]]; then
            echo "Introduza as informações personalizadas:"
            read -p "País (ex: PT): " COUNTRY
            read -p "Estado (ex: Lx): " STATE
            read -p "Cidade (ex: Lisboa): " CITY
            read -p "Empresa (ex: ATEC): " COMPANY
            read -p "Departamento (ex: GRSI): " DEPARTMENT
            read -p "Nome do Servidor (ex: ATEC-FTPSVR): " CN
            log_msg "INFO: Informações do certificado personalizadas pelo utilizador"
        else
            log_msg "INFO: Usando informações pré-definidas do certificado"
        fi
        
        # Gerar certificado auto-assinado
        echo "Gerar certificado self-signed"
        log_msg "INFO: Gerando certificado auto-assinado TLS"
        
        # Criar diretórios se não existirem
        mkdir -p /etc/pki/tls/certs
        mkdir -p /etc/ssl/private
        
        # Usar RSA 2048 bits (mais compatível que EC)
        openssl req -x509 -nodes -newkey rsa:2048 -keyout vsftpd.pem -out vsftpd.pem -days 365 -subj "/C=$COUNTRY/ST=$STATE/L=$CITY/O=$COMPANY/OU=$DEPARTMENT/CN=$CN"
        
        check_success "Certificado TLS gerado em $CERT_PATH"
        echo "Certificado criado com sucesso!"
        
        # Configurar permissões dos certificados
        chmod 644 "$CERT_PATH"
        chmod 600 "$CERT_KEY_PATH"
        log_msg "INFO: Permissões dos certificados configuradas"
        
        # Adicionar configurações TLS ao vsftpd.conf
        echo "Configurando VSFTPD para usar TLS..."
        log_msg "INFO: Aplicando configurações TLS ao VSFTPD"
        
        cat >> /etc/vsftpd/vsftpd.conf << 'EOF'

# =============================================================================
# CONFIGURAÇÕES TLS/FTPS
# =============================================================================
# Ativa SSL/TLS
ssl_enable=YES

# Força SSL para transferências de dados
force_local_data_ssl=YES

# Força SSL para autenticação
force_local_logins_ssl=YES

# Ficheiros do certificado
rsa_cert_file=/etc/pki/tls/certs/vsftpd.pem
rsa_private_key_file=/etc/ssl/private/vsftpd.pem

# Versões TLS suportadas
ssl_tlsv1=YES

# Configurações adicionais de segurança
ssl_sslv2=NO
ssl_sslv3=NO
require_ssl_reuse=NO
EOF
        
        check_success "Configurações TLS aplicadas ao VSFTPD"
        echo "Configurações TLS aplicadas!"
        
        # Reiniciar serviço VSFTPD
        systemctl restart vsftpd
        check_success "Serviço VSFTPD reiniciado com TLS"
        echo "VSFTPD reiniciado com sucesso!"
        
        # Adicionar porta FTPS (990) ao firewall
        firewall-cmd --add-port=990/tcp --permanent
        firewall-cmd --reload
        check_success "Porta FTPS (990) adicionada ao firewall"
        echo "Firewall configurado para FTPS!"
        
        echo -e "\nConfiguração FTPS concluída com sucesso!"
        echo ""
        echo "INFORMAÇÕES IMPORTANTES:"
        echo "• Certificado gerado: $CERT_PATH"
        echo "• Válido por 1 ano (365 dias)"
        echo "• Porta FTPS: 990"
        echo "• Conexões não seguras serão rejeitadas"
        echo ""
        echo "Para conectar via FTPS:"
        echo "• Cliente FTP: Use FTPS (FTP sobre SSL/TLS)"
        echo "• Porta: 990 (FTPS) ou 21 (FTP com SSL)"
        echo "• Certificado: Self-signed (aceite o aviso de segurança)"
        
        log_msg "SUCCESS: Configuração FTPS concluída com sucesso"
        ;;
        
    *)
        echo -e "\nOPÇÃO INVÁLIDA!"
        log_msg "ERROR: Opção inválida selecionada: $OPC"
        echo "Por favor, execute o script novamente e escolha uma opção válida (1-7)."
        exit 1
        ;;
esac

# =============================================================================
# FINALIZAÇÃO DO SCRIPT
# =============================================================================

echo -e "\n+========================================================+"
echo -e "|                SCRIPT CONCLUÍDO COM SUCESSO!           |"
echo -e "+========================================================+"
echo -e "|                                                         |"
echo -e "| Logs disponíveis em: $LOG_FILE"
echo -e "|                                                         |"
echo -e "| Para verificar o status do VSFTPD:                     |"
echo -e "|   systemctl status vsftpd                              |"
echo -e "|                                                         |"
echo -e "| Para verificar os logs do VSFTPD:                      |"
echo -e "|   journalctl -u vsftpd                                 |"
echo -e "|                                                         |"
echo -e "| Para testar a conexão FTP:                             |"
echo -e "|   ftp localhost                                         |"
echo -e "+========================================================+"

log_msg "=== Script de configuração VSFTPD concluído com sucesso ==="
