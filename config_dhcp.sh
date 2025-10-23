#!/bin/bash

# variaveis
LOG_FILE="/var/log/config_dhcp.log"
INTERFACE_EXTERNA=""
INTERFACE_INTERNA=""
CLASSE_REDE=""
PRIMEIRO_OCTETO=""
SEGUNDO_OCTETO=""
TERCEIRO_OCTETO=""
REDE_BASE=""
REDE=""
IP_INICIO=""
IP_FIM=""
POOL_INICIO=""
POOL_FIM=""
GATEWAY=""
IP_DHCP=""
IP_DNS1=""
IP_DNS2=""
CONTADOR=""
CURRENT_ZONE=""
HABILITAR_NAT=""
HOSTNAME_RESERV=""
IPS_RESERVADOS=""
IP_FORWARD_STATUS=""
IP_RESERVADO=""
MAC_ADDRESS=""
MAC_DHCP=""
RESERVATIONS_FILE=""
SELINUX_STATUS=""



# funcao para inserir logs
log_msg() {
  # 
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# funcao para verificar sucesso do comando
check_success() {
  if [ $? -eq 0 ]; then
    log_msg "sucesso: $1"
  else
    log_msg "erro: $1"
    exit 1
  fi
}

log_msg "=== iniciando configuracao do servidor dhcp/dns ==="

# passo 1: analise das interfaces de rede
log_msg "passo 1: analisando interfaces de rede..."
echo -e "\n======================================
=== ANALISE DAS INTERFACES DE REDE ===
======================================\n"
# lista as interfaces com informacoes sobre conectividade
nmcli device status

echo -e "\nInterfaces detectadas:"
# lista somente o nome das interfaces, excluindo o 'loopback'
ls /sys/class/net | grep -v lo
echo -e "\nInsira o nome da interface que deseja utilizar para:"

# selecao da interface externa
while true; do
  read -p "Rede externa: " INTERFACE_EXTERNA
  if ls /sys/class/net | grep -v lo | grep -qx "$INTERFACE_EXTERNA"; then
    if [ "$INTERFACE_EXTERNA" = "$INTERFACE_INTERNA" ]; then
      echo -e "\nAs interfaces interna e externa nao podem ser iguais!\nEscolha outra interface.\n"
    else
      #echo "interface externa selecionada: $INTERFACE_EXTERNA"
      break
    fi
  else
    echo -e "\nO nome da placa de rede deve ser exatamente como aparece na lista acima"
  fi
done

# selecao da interface interna
while true; do
  read -p "Rede interna: " INTERFACE_INTERNA
  if ls /sys/class/net | grep -v lo | grep -qx "$INTERFACE_INTERNA"; then
    #echo "interface interna selecionada: $INTERFACE_INTERNA"
    break
  else
    echo -e "\nO nome da placa de rede deve ser exatamente como aparece na lista acima"
  fi
done

nmcli connection up "$INTERFACE_INTERNA" >>"$LOG_FILE" 2>&1

echo ""
read -p "pressione ENTER para continuar..."



# passo 2: teste de conectividade antes da instalacao
log_msg "passo 2: testando conectividade com a internet..."
echo -e "\n=============================================
=== TESTE DE CONECTIVIDADE COM A INTERNET ===
=============================================\n"

if ping -c 3 8.8.8.8 >/dev/null 2>&1; then
  log_msg "conectividade ok: acesso a internet confirmado"
else
  log_msg "erro: sem conectividade com a internet. verifique a conexao de rede."
  exit 1
fi

echo ""
read -p "pressione ENTER para continuar..."



# passo 3: instalacao do kea dhcp
log_msg "passo 3: verificando e instalando servico kea dhcp..."
echo -e "\n==================================
=== INSTALACAO SERVICO DE DHCP ===
==================================\n"

if rpm -q kea >/dev/null 2>&1; then
  log_msg "kea dhcp ja esta instalado"
else
  log_msg "instalando kea dhcp..."
  dnf install -y kea
  check_success "instalacao do kea dhcp"
fi

if rpm -q kea >/dev/null 2>&1; then
  log_msg "kea dhcp instalado com sucesso"
else
  log_msg "erro: falha na instalacao do kea dhcp"
  exit 1
fi



# passo 4: configuracao da rede e intervalo de ips
log_msg "passo 4: configurando rede e intervalo de ips..."
echo -e "\n===============================
=== SELECAO DO TIPO DE REDE ===
===============================\n"

echo "Escolha o tipo de rede privada:"
echo " 1) classe A (10.0.0.0 - 10.255.255.255)"
echo " 2) classe B (172.16.0.0 - 172.31.255.255)"
echo -e " 3) classe C (192.168.0.0 - 192.168.255.255)\n"

while true; do
  read -p "digite sua escolha (1-3): " CLASSE_REDE

  case $CLASSE_REDE in

  # CLASSE A #########################################################################################
  1)
    PRIMEIRO_OCTETO="10"
    echo -e "\nRede classe A selecionada\n-------------------------"

    # insere e valida o segundo octeto
    while true; do
      read -p "Digite o segundo octeto (0-255): ${PRIMEIRO_OCTETO}." SEGUNDO_OCTETO
      if [ "$SEGUNDO_OCTETO" -ge 0 ] 2>/dev/null && [ "$SEGUNDO_OCTETO" -le 255 ] 2>/dev/null; then
        break
      else
        echo "Octeto invalido! digite um numero entre 0 e 255."
      fi
    done

    # insere e valida o terceiro octeto
    while true; do
      read -p "Digite o terceiro octeto (0-255): ${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}." TERCEIRO_OCTETO
      if [ "$TERCEIRO_OCTETO" -ge 0 ] 2>/dev/null && [ "$TERCEIRO_OCTETO" -le 255 ] 2>/dev/null; then
        break
      else
        echo "Octeto invalido! Digite um numero entre 0 e 255"
      fi
    done

    REDE_BASE="${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}.${TERCEIRO_OCTETO}."

    while true; do
      echo ""
      read -p "Digite o CIDR (8-30): ${REDE_BASE}0/" CIDR
      if [ "$CIDR" -ge 8 ] 2>/dev/null && [ "$CIDR" -le 30 ] 2>/dev/null; then

        break
      else
        echo "CIDR invalido. Digite um numero entre 8 e 30"
      fi
    done

    break
  ;;

  # CLASSE B ###########################################################################################
  2)
    PRIMEIRO_OCTETO="172"
    echo -e "\nRede classe B selecionada (172.16.0.0)\n-------------------------"

    while true; do
      read -p "Digite o segundo octeto (16-31): ${PRIMEIRO_OCTETO}." SEGUNDO_OCTETO
      if [ "$SEGUNDO_OCTETO" -ge 16 ] 2>/dev/null && [ "$SEGUNDO_OCTETO" -le 31 ] 2>/dev/null; then
        break
      else
        echo "Octeto invalido! Digite um numero entre 16 e 31"
      fi
    done

    while true; do
      read -p "Digite o terceiro octeto (0-255): ${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}." TERCEIRO_OCTETO
      if [ "$TERCEIRO_OCTETO" -ge 0 ] 2>/dev/null && [ "$TERCEIRO_OCTETO" -le 255 ] 2>/dev/null; then
        break
      else
        echo "Octeto invalido! Digite um numero entre 0 e 255"
      fi
    done

    REDE_BASE="${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}.${TERCEIRO_OCTETO}."

    while true; do
      echo ""
      read -p "Digite o CIDR (12-30): ${REDE_BASE}0/" CIDR
      if [ "$CIDR" -ge 12 ] 2>/dev/null && [ "$CIDR" -le 30 ] 2>/dev/null; then
        break
      else
        echo "CIDR invalido. Digite um numero entre 12 e 30"
      fi
    done

    break
    ;;

  # CLASSE C #############################################################################################
  3)
    PRIMEIRO_OCTETO="192"
    SEGUNDO_OCTETO="168"
    echo -e "\nRede classe C selecionada\n-------------------------"

    while true; do
      read -p "Digite o terceiro octeto (0-255): ${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}." TERCEIRO_OCTETO
      if [ "$TERCEIRO_OCTETO" -ge 0 ] 2>/dev/null && [ "$TERCEIRO_OCTETO" -le 255 ] 2>/dev/null; then
        break
      else
        echo "Octeto invalido! digite um numero entre 0 e 255."
      fi
    done

    REDE_BASE="${PRIMEIRO_OCTETO}.${SEGUNDO_OCTETO}.${TERCEIRO_OCTETO}."

    while true; do
      echo ""
      read -p "Digite o CIDR (16-30): ${REDE_BASE}0/" CIDR
      if [ "$CIDR" -ge 16 ] 2>/dev/null && [ "$CIDR" -le 30 ] 2>/dev/null; then
        break
      else
        echo "CIDR invalido. Digite um numero entre 16 e 30"
      fi
    done

    break
    ;;

  *)
    echo "Opcao invalida! digite 1, 2 ou 3."
    ;;
  esac
done

REDE="${REDE_BASE}0/${CIDR}"
echo -e "\nRede: ${REDE}\n"
read -p "pressione ENTER para continuar..."



# passo 5: IP estatico do servidor DHCP
log_msg "passo 5: definicao do IP estatico do servidor DHCP..."
echo -e "\n===========================\n=== IP DO SERVIDOR DHCP ===\n===========================\n"

while true; do

  echo -e "Qual o IP do servidor DHCP (1-254)?"
  read -p "${REDE_BASE}" QUARTO_OCTETO
  if [ "$QUARTO_OCTETO" -ge 1 ] 2>/dev/null && [ "$QUARTO_OCTETO" -le 254 ] 2>/dev/null; then
    IP_DHCP="${REDE_BASE}${QUARTO_OCTETO}"
    break
  else
    echo "Octeto invalido! digite um numero entre 1 e 254."
 fi

done

log_msg "IP do servidor DHCP configurado: ${IP_DHCP}"



# PASSO 6: Configuracao de NAT/Gateway
log_msg "passo 6: configurando compartilhamento de internet (NAT)..."
echo -e "\n==========================================\n=== COMPARTILHAMENTO DE INTERNET (NAT) ===\n==========================================\n"
echo "O servidor DHCP pode atuar como gateway/roteador para fornecer"
echo "acesso a internet aos clientes da rede interna."
echo ""
echo "ATENCAO: Se ja existir um roteador na rede que fornece internet,"
echo "responda 'nao' para evitar conflitos de rede."
echo ""

while true; do
  read -p "Deseja habilitar compartilhamento de internet (NAT) (s/n)? " HABILITAR_NAT
  case "$HABILITAR_NAT" in
    s | S | sim | Sim | SIM | y | yes | Yes | YES)
      HABILITAR_NAT="yes"
      log_msg "NAT/Gateway sera configurado"
      # Se NAT esta habilitado, o servidor DHCP deve ser o gateway
      GATEWAY=$IP_DHCP
      echo -e "\nO servidor DHCP (${IP_DHCP}) sera configurado como gateway da rede.\n"

      break
    ;;

    n | N | nao | Nao | NAO | no | No | NO)
      HABILITAR_NAT="no"
      log_msg "NAT/Gateway NAO sera configurado"
      echo ""

      while true; do
        read -p "Deseja configurar um IP de Gateway existente (s/n)? " RESPOSTA
        
        case $RESPOSTA in
          s | S | sim | Sim | SIM | y | yes | Yes | YES)
          echo ""
          read -p "O Gateway esta na rede interna do servidor DHCP (s/n)? " RESPOSTA

          case $RESPOSTA in
            s | S | sim | Sim | SIM | y | yes | Yes | YES)
              echo ""
              read -p "informe o IP do Gateway (1-254): ${REDE_BASE}" GW_OCT
              if [ "$GW_OCT" -ge 1 ] 2>/dev/null && [ "$GW_OCT" -le 254 ] 2>/dev/null; then
                GATEWAY="${REDE_BASE}${GW_OCT}"
                echo -e "\nGateway configurado: ${GATEWAY}\n"
              else
                echo "Valor invalido! Digite um numero entre 1 e 254."
                continue
              fi

              break
            ;;

            n | N | nao | Nao | NAO | no | No | NO)
              echo -e "\nO Gateway esta em uma rede externa"
              read -p "Informe o IP do Gateway (exemplo: X.X.X.X): " GATEWAY
              
              break
            ;;

            *)
              echo "Opcao invalida! Digite 's' ou 'n'."
            ;;

          esac

          break
          ;;

          n | N | nao | Nao | NAO | no | No | NO)
            GATEWAY=""

            break
          ;;

          *)
            echo "Opcao invalida! Digite 's' ou 'n'."

          ;;

        esac

      done

      break
    ;;

    *)
      echo "Opcao invalida! Digite 's' ou 'n'."

    ;;

  esac

done

log_msg "IP de Gateway configurado: ${GATEWAY}"

echo ""
read -p "pressione ENTER para continuar..."



# passo 7: configuracao de dns
log_msg "passo 7: configurando dns..."
echo -e "\n==================\n=== IPs DE DNS ===\n==================\n"

echo -e "Configure o ip estatico do servidor DNS\n"

while true; do
    read -p "O servidor DHCP tem servico de DNS (s/n)? " RESPOSTA

    case "$RESPOSTA" in
      s | S | sim | Sim | SIM | y | yes | Yes | YES)
        IP_DNS1=$IP_DHCP
        echo -e "\nIp do servidor dns: $IP_DNS1\n"

        read -p "Deseja inserir IP de DNS secundario (s/n)? " RESPOSTA

        while true; do
          case "$RESPOSTA" in
            s | S | sim | Sim | SIM | y | yes | Yes | YES)
              read -p "Insira o IP do segundo DNS (exemplo: X.X.X.X): " IP_DNS2

              break
            ;;

            n | N | nao | Nao | NAO | no | No | NO)
             IP_DNS2=""

             break
            ;;

            *)
              echo -e "Opcao invalida! Digite 's' ou 'n'\n."
            ;;

          esac
        done

      break
      ;;

    n | N | nao | Nao | NAO | no | No | NO)
      echo -e "\nInsira os IPs de DNS (pressione 'ENTER' para deixar em branco).\n"
      read -p "IP de DNS primario (X.X.X.X): " IP_DNS1
      read -p "IP de DNS secundario (X.X.X.X): " IP_DNS2

      break
    ;;

    *)
      echo -e "Opcao invalida! Digite 's' ou 'n'\n."
    ;;
    esac
done



# passo 8: configuracao do intervalo de ips dinamicos
log_msg "passo 8: configurando intervalo de ips..."
echo -e "\n==================================\n=== INTERVALO DE IPs DINAMICOS ===\n==================================\n"

echo -e "Configure o intervalo de ips dinamicos para a rede ${REDE_BASE}0/${CIDR}\n"

while true; do
  read -p "IP inicial (1-254): $REDE_BASE" IP_INICIO
  if [ "$IP_INICIO" -ge 1 ] 2>/dev/null && [ "$IP_INICIO" -le 254 ] 2>/dev/null; then
    break
  else
    echo "valor invalido. digite um numero entre 1 e 254."
  fi
done

while true; do
  read -p "IP final ($((${IP_INICIO} + 1))-254): $REDE_BASE" IP_FIM
  if [ "$IP_FIM" -gt "$IP_INICIO" ] 2>/dev/null && [ "$IP_FIM" -le 254 ] 2>/dev/null; then
    break
  else
    echo "valor invalido. digite um numero entre $((${IP_INICIO} + 1)) e 254."
  fi
done

POOL_INICIO="$REDE_BASE$IP_INICIO"
POOL_FIM="$REDE_BASE$IP_FIM"
log_msg "pool dhcp configurado: $POOL_INICIO - $POOL_FIM"



# passo 9: IPs reservados
log_msg "passo 9: configurando IPs reservados..."
echo -e "\n======================\n=== IPs RESERVADOS ===\n======================\n"

# Criar arquivo temporario para armazenar reservas
RESERVATIONS_FILE="/tmp/dhcp_reservations.txt" > "$RESERVATIONS_FILE"

# Perguntar se deseja configurar reserva de IP para outro servidor
while true; do
    read -p "Deseja configurar IP reservado para outro servidor na rede interna (s/n)? " RESPOSTA
    
    case "$RESPOSTA" in
        s | S | sim | Sim | SIM | y | yes | Yes | YES)
            log_msg "iniciando configuracao de IP reservado..."
            
            # loop para permitir adicionar multiplas reservas
            while true; do
                echo -e "\nNova Reserva de IP\n------------------"
                
                # Inicializar variaveis
                MAC_ADDRESS=""
                HOSTNAME_RESERV=""
                IP_RESERVADO=""
                
                # solicita MAC address (obrigatorio para Kea)
                echo "Informacoes para identificacao do servidor:"
                echo "(MAC Address e obrigatorio para reservas no Kea DHCP)"
                echo ""
                
                while true; do
                    read -p "Endereco MAC (formato: XX:XX:XX:XX:XX:XX): " MAC_ADDRESS
                    
                    # validar formato MAC
                    if [[ "$MAC_ADDRESS" =~ ^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$ ]]; then
                        break
                    else
                        echo "Erro: Formato de MAC invalido! Use o formato XX:XX:XX:XX:XX:XX"
                    fi
                done
                            
                # solicitar hostname (opcional)
                read -p "Hostname do servidor (ou deixe em branco): " HOSTNAME_RESERV
                
                # solicita IP para reserva
                while true; do
                    echo -e "\nDigite o IP reservado para este servidor:"
                    read -p " ${REDE_BASE}" QUARTO_OCTETO_RESERV
                    
                    if [ "$QUARTO_OCTETO_RESERV" -ge 1 ] 2>/dev/null && [ "$QUARTO_OCTETO_RESERV" -le 254 ] 2>/dev/null; then
                        IP_RESERVADO="${REDE_BASE}${QUARTO_OCTETO_RESERV}"
                        
                        # verificar se nao e o mesmo IP do servidor DHCP
                        if [ "$IP_RESERVADO" = "$IP_DHCP" ]; then
                            echo "Erro: Este IP ja esta sendo usado pelo servidor DHCP!"
                            continue
                        fi
                        
                        # Verificar se nao e o mesmo IP do Gateway (se configurado)
                        if [ -n "$GATEWAY" ] && [ "$IP_RESERVADO" = "$GATEWAY" ]; then
                            echo "Erro: Este IP ja esta sendo usado pelo Gateway!"
                            continue
                        fi
                        
                        # Verificar se ja existe reserva com este IP
                        if grep -q " $IP_RESERVADO$" "$RESERVATIONS_FILE" 2>/dev/null; then
                            echo "Erro: Este IP ja foi reservado anteriormente!"
                            continue
                        fi
                        
                        # Verificar se esta na faixa do pool (avisar o usuario)
                        if [ -n "$POOL_INICIO" ] && [ -n "$POOL_FIM" ]; then
                            echo -e "\nAviso: Certifique-se de que este IP nao esta na faixa do pool dinamico."
                            echo "Pool configurado: $POOL_INICIO - $POOL_FIM"
                            echo -e "\nIP reservado: $IP_RESERVADO"
                        fi
                        
                        read -p "Confirma este IP (s/n)? " CONFIRMA_IP
                        case "$CONFIRMA_IP" in
                            s | S | sim | Sim | SIM | y | yes | Yes | YES)
                                break
                                ;;
                            *)
                                continue
                                ;;
                        esac
                    else
                        echo "Octeto invalido! Digite um numero entre 1 e 254."
                    fi
                done
                
                # Resumo da reserva
                echo -e "\nResumo da Reserva\n-----------------"
                echo "MAC Address: $MAC_ADDRESS"
                if [ -n "$HOSTNAME_RESERV" ]; then
                    echo "Hostname: $HOSTNAME_RESERV"
                fi
                echo "IP Reservado: $IP_RESERVADO"
                echo ""
                
                # Confirmar reserva
                read -p "Confirma esta reserva (s/n)? " CONFIRMA_RESERVA
                case "$CONFIRMA_RESERVA" in
                    s | S | sim | Sim | SIM | y | yes | Yes | YES)
                        # Salvar reserva no arquivo temporario (formato: MAC HOSTNAME IP)
                        echo "$MAC_ADDRESS $HOSTNAME_RESERV $IP_RESERVADO" >> "$RESERVATIONS_FILE"
                        log_msg "Reserva configurada - IP: $IP_RESERVADO, MAC: $MAC_ADDRESS, Hostname: $HOSTNAME_RESERV"
                        echo "Reserva adicionada com sucesso!"
                        
                        # Perguntar se deseja adicionar outra reserva
                        echo ""
                        read -p "Deseja adicionar outra reserva de IP (s/n)? " ADICIONAR_RESERVA
                        case "$ADICIONAR_RESERVA" in
                            s | S | sim | Sim | SIM | y | yes | Yes | YES)
                                continue
                                ;;
                            *)
                                break
                                ;;
                        esac
                        ;;
                    *)
                        echo "Reserva cancelada."
                        read -p "Deseja tentar novamente (s/n)? " TENTAR_NOVAMENTE
                        case "$TENTAR_NOVAMENTE" in
                            s | S | sim | Sim | SIM | y | yes | Yes | YES)
                                continue
                                ;;
                            *)
                                break
                                ;;
                        esac
                        ;;
                esac
            done
            
            # Mostrar resumo final de todas as reservas
            if [ -s "$RESERVATIONS_FILE" ]; then
                echo -e "\n=== RESUMO DE TODAS AS RESERVAS ==="
                CONTADOR=1
                while read -r MAC HOST IP; do
                    echo -e "\nReserva $CONTADOR:"
                    echo "  MAC Address: $MAC"
                    [ -n "$HOST" ] && echo "  Hostname: $HOST"
                    echo "  IP: $IP"
                    ((CONTADOR++))
                done < "$RESERVATIONS_FILE"
                echo ""
            fi
            
            break
            ;;
            
        n | N | nao | Nao | NAO | no | No | NO)
            log_msg "nenhuma reserva de IP configurada"
            break
            ;;
            
        *)
            echo "Opcao invalida! Digite 's' ou 'n'."
            ;;
    esac
done

echo ""
read -p "pressione ENTER para continuar..."

log_msg "passo 9 concluido"

# passo 10: aplicando configuracoes
log_msg "passo 10: aplicando configuracoes..."
log_msg "=== configuracao de rede ==="
log_msg "Rede: $REDE"
log_msg "CIDR: $CIDR"
log_msg "Gateway: ${GATEWAY:- }"
log_msg "IP do servidor DHCP: $IP_DHCP"
log_msg "Intervalo de IPs dinamicos: $POOL_INICIO - $POOL_FIM"
log_msg "DNS primario: ${IP_DNS1:- }"
log_msg "DNS secundario: ${IP_DNS2:- }"
log_msg "NAT habilitado: $HABILITAR_NAT"

nmcli connection modify "$INTERFACE_INTERNA" ipv4.addresses "$IP_DHCP/$CIDR" >>"$LOG_FILE" 2>&1
[ -n "$GATEWAY" ] && nmcli connection modify "$INTERFACE_INTERNA" ipv4.gateway "$GATEWAY" >>"$LOG_FILE" 2>&1
nmcli connection modify "$INTERFACE_INTERNA" ipv4.dns "$IP_DNS1,$IP_DNS2" >>"$LOG_FILE" 2>&1
nmcli connection modify "$INTERFACE_INTERNA" ipv4.method manual >>"$LOG_FILE" 2>&1
#nmcli connection up "$INTERFACE_INTERNA" >>"$LOG_FILE" 2>&1
check_success "configuracao de ip estatico na interface $INTERFACE_INTERNA"

# Obter MAC address da interface interna para reservar o IP do servidor DHCP
MAC_DHCP=$(cat /sys/class/net/"$INTERFACE_INTERNA"/address)
log_msg "MAC do servidor DHCP ($INTERFACE_INTERNA): $MAC_DHCP"

# preparar array de reservas (inclui o servidor DHCP como primeira reserva)
IPS_RESERVADOS=$(awk -v mac_dhcp="$MAC_DHCP" -v ip_dhcp="$IP_DHCP" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
BEGIN {
  sep=""
  printf("%s{ \"hw-address\": \"%s\", \"ip-address\": \"%s\" }", sep, mac_dhcp, ip_dhcp)
  sep=","
}
{
  mac=trim($1)
  ip=trim($NF)
  if (mac ~ /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/ && ip ~ /^[0-9.]+$/) {
    printf("%s{ \"hw-address\": \"%s\", \"ip-address\": \"%s\" }", sep, mac, ip)
    sep=","
  }
}
END { print "" }
' "$RESERVATIONS_FILE")

log_msg "Reservas configuradas: $IPS_RESERVADOS"

# criando configuracao do kea dhcp
log_msg "criando configuracao do kea dhcp..."
cp /etc/kea/kea-dhcp4.conf /etc/kea/kea-dhcp4.conf.backup 2>/dev/null
check_success "backup do kea-dhcp4.conf criado"

cat >/etc/kea/kea-dhcp4.conf <<EOF
{
  "Dhcp4": {
    "interfaces-config": { "interfaces": [ "$INTERFACE_INTERNA" ] },
    "lease-database": {
      "type": "memfile",
      "persist": true,
      "name": "/var/lib/kea/dhcp4.leases"
    },
    "expired-leases-processing": {
      "reclaim-timer-wait-time": 10,
      "flush-reclaimed-timer-wait-time": 25,
      "hold-reclaimed-time": 3600,
      "max-reclaim-leases": 100,
      "max-reclaim-time": 250,
      "unwarned-reclaim-cycles": 5
    },
    "renew-timer": 900,
    "rebind-timer": 1800,
    "valid-lifetime": 3600,
    "option-data": [
      { "name": "domain-name-servers", "data": "$IP_DNS1,$IP_DNS2" },
      { "name": "domain-name",         "data": "local.domain" }
    ],
    "subnet4": [
      {
        "id": 1,
        "subnet": "$REDE",
        "pools": [ { "pool": "$POOL_INICIO-$POOL_FIM" } ],
        "option-data": [
          { "name": "routers", "data": "$GATEWAY" }
        ],
        "reservations": [
          $IPS_RESERVADOS
        ]
      }
    ],
    "loggers": [
      {
        "name": "kea-dhcp4",
        "output-options": [ { "output": "/var/log/kea/kea-dhcp4.log" } ],
        "severity": "INFO",
        "debuglevel": 0
      }
    ]
  }
}
EOF

check_success "criacao da configuracao do kea dhcp"
chown root:kea /etc/kea/kea-dhcp4.conf
chmod 640 /etc/kea/kea-dhcp4.conf
check_success "permissoes ajustadas para kea-dhcp4.conf"



# PASSO 11: Configurar NAT/IP Forwarding se habilitado
if [ "$HABILITAR_NAT" = "yes" ]; then
  log_msg "passo 11: configurando NAT e IP forwarding..."
  echo -e "\n================================\n=== CONFIGURANDO NAT/GATEWAY ===\n================================\n"
  
  # ETAPA 1: Habilitar IP forwarding permanentemente
  log_msg "etapa 1: habilitando IP forwarding no kernel..."
  
  # Criar arquivo dedicado em sysctl.d (melhor prática)
  echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-ip-forward.conf
  
  # Aplicar imediatamente
  sysctl -w net.ipv4.ip_forward=1 >>"$LOG_FILE" 2>&1
  check_success "habilitacao do IP forwarding"
  
  # Verificar se foi ativado
  IP_FORWARD_STATUS=$(cat /proc/sys/net/ipv4/ip_forward)
  if [ "$IP_FORWARD_STATUS" = "1" ]; then
    log_msg "IP forwarding ativo: OK"
    echo "IP forwarding: ATIVADO"
  else
    log_msg "ERRO: IP forwarding nao foi ativado!"
    echo "ERRO: IP forwarding falhou!"
    exit 1
  fi
  
  # ETAPA 2: Configurar NAT usando firewalld
  if systemctl is-active --quiet firewalld; then
    log_msg "etapa 2: configurando NAT usando firewalld..."
    
    # 2.1: Configurar zonas
    log_msg "configurando zonas do firewall..."
    firewall-cmd --permanent --zone=external --change-interface="$INTERFACE_EXTERNA" >>"$LOG_FILE" 2>&1
    check_success "interface externa ($INTERFACE_EXTERNA) -> zona external"
    
    firewall-cmd --permanent --zone=internal --change-interface="$INTERFACE_INTERNA" >>"$LOG_FILE" 2>&1
    check_success "interface interna ($INTERFACE_INTERNA) -> zona internal"
    
    # 2.2: Habilitar masquerading na zona EXTERNAL (interface com internet)
    log_msg "habilitando masquerade (NAT)..."
    firewall-cmd --permanent --zone=external --add-masquerade >>"$LOG_FILE" 2>&1
    check_success "masquerade na zona external"
    
    # 2.3: Adicionar rede interna como fonte confiavel
    log_msg "adicionando rede interna como fonte confiavel..."
    firewall-cmd --permanent --zone=internal --add-source="${REDE}" >>"$LOG_FILE" 2>&1
    check_success "rede ${REDE} adicionada a zona internal"
    
    # 2.4: Permitir servicos na zona interna
    log_msg "configurando servicos na zona interna..."
    firewall-cmd --permanent --zone=internal --add-service=dhcp >>"$LOG_FILE" 2>&1
    firewall-cmd --permanent --zone=internal --add-port=67/udp >>"$LOG_FILE" 2>&1
    check_success "servico DHCP habilitado na zona internal"
    
    # 2.5: Regras de FORWARD (permitir trafego entre interfaces)
    log_msg "configurando regras de forwarding..."
    
    # Permitir trafego da rede interna para externa
    firewall-cmd --permanent --direct --add-rule ipv4 filter FORWARD 0 \
      -i "$INTERFACE_INTERNA" -o "$INTERFACE_EXTERNA" -j ACCEPT >>"$LOG_FILE" 2>&1
    check_success "forward: interna -> externa"
    
    # Permitir trafego de retorno (conexoes estabelecidas)
    firewall-cmd --permanent --direct --add-rule ipv4 filter FORWARD 0 \
      -i "$INTERFACE_EXTERNA" -o "$INTERFACE_INTERNA" -m state --state RELATED,ESTABLISHED -j ACCEPT >>"$LOG_FILE" 2>&1
    check_success "forward: externa -> interna (ESTABLISHED,RELATED)"
    
    # 2.6: Recarregar firewalld para aplicar mudancas
    log_msg "aplicando configuracoes do firewall..."
    firewall-cmd --reload >>"$LOG_FILE" 2>&1
    check_success "reload do firewalld"
    
    # 2.7: Exibir configuracao aplicada
    echo -e "\n=== CONFIGURACAO APLICADA ==="
    echo -e "\nZONA EXTERNAL (Internet):"
    firewall-cmd --zone=external --list-all | tee -a "$LOG_FILE"
    echo -e "\nZONA INTERNAL (Clientes):"
    firewall-cmd --zone=internal --list-all | tee -a "$LOG_FILE"
    
    log_msg "NAT configurado com sucesso usando firewalld"
    echo -e "\nNAT configurado com sucesso usando firewalld"
    
  else
    # FALLBACK: Usar iptables se firewalld nao estiver ativo
    log_msg "AVISO: firewalld nao esta ativo!"
    log_msg "configurando NAT usando iptables..."
    
    # Carregar modulos necessarios
    modprobe iptable_nat >>"$LOG_FILE" 2>&1
    modprobe nf_conntrack >>"$LOG_FILE" 2>&1
    
    # Limpar regras existentes (cuidado!)
    iptables -t nat -F >>"$LOG_FILE" 2>&1
    iptables -F FORWARD >>"$LOG_FILE" 2>&1
    
    # Configurar regras de NAT
    iptables -t nat -A POSTROUTING -o "$INTERFACE_EXTERNA" -j MASQUERADE >>"$LOG_FILE" 2>&1
    check_success "regra NAT (MASQUERADE)"
    
    # Configurar regras de FORWARD
    iptables -A FORWARD -i "$INTERFACE_INTERNA" -o "$INTERFACE_EXTERNA" -j ACCEPT >>"$LOG_FILE" 2>&1
    iptables -A FORWARD -i "$INTERFACE_EXTERNA" -o "$INTERFACE_INTERNA" -m state --state RELATED,ESTABLISHED -j ACCEPT >>"$LOG_FILE" 2>&1
    check_success "regras de FORWARD"
    
    # Salvar regras permanentemente
    if [ -d /etc/sysconfig ]; then
      iptables-save > /etc/sysconfig/iptables 2>>"$LOG_FILE"
      log_msg "regras iptables salvas em /etc/sysconfig/iptables"
      
      # Habilitar servico iptables
      systemctl enable iptables >>"$LOG_FILE" 2>&1 || log_msg "aviso: servico iptables nao disponivel"
    fi
    
    log_msg "NAT configurado com sucesso usando iptables"
    echo "NAT configurado usando iptables"
  fi
  
  echo -e "\n=== CONFIGURACAO NAT CONCLUIDA ==="
  echo "Os clientes da rede ${REDE} poderao acessar a internet atraves deste servidor."
  echo ""
  read -p "pressione ENTER para continuar..."
fi



# passo 12: configurando e iniciando serviço kea-dhcp4
log_msg "passo 12: testando sintaxe da configuracao do kea-dhcp4..."
kea-dhcp4 -t /etc/kea/kea-dhcp4.conf >>"$LOG_FILE" 2>&1
check_success "configuracao do kea-dhcp4 validada"

log_msg "passo 11: habilitando kea-dhcp4.service"
systemctl enable kea-dhcp4.service >> "$LOG_FILE" 2>&1
check_success "autostart do kea-dhcp4 habilitado"

log_msg "passo 11: iniciando kea-dhcp4.service"
systemctl start kea-dhcp4.service >> "$LOG_FILE" 2>&1

log_msg "verificando status do kea-dhcp4.service"
if systemctl is-active kea-dhcp4.service >/dev/null; then
  log_msg "serviço kea-dhcp4 iniciado com sucesso"
else
  log_msg "erro: falha ao iniciar o serviço kea-dhcp4"
  journalctl -xeu kea-dhcp4.service >> "$LOG_FILE" 2>&1
  exit 1
fi



# passo 13: configurando firewall para DHCP (sem NAT)
if [ "$HABILITAR_NAT" != "yes" ]; then
  log_msg "passo 13: configurando firewall para DHCP (sem NAT)..."
  echo -e "\n========================================\n=== FIREWALL PARA DHCP (SEM NAT) ===\n========================================\n"

  if systemctl is-active --quiet firewalld; then
    # Verificar zona atual da interface interna
    CURRENT_ZONE=$(firewall-cmd --get-zone-of-interface="$INTERFACE_INTERNA")
    if [ "$CURRENT_ZONE" != "internal" ]; then
      firewall-cmd --permanent --zone=internal --change-interface="$INTERFACE_INTERNA"
      check_success "interface interna atribuída à zona internal"
    else
      log_msg "interface interna já está na zona internal"
    fi

    # Abrir porta DHCP e serviço
    firewall-cmd --permanent --zone=internal --add-service=dhcp
    firewall-cmd --permanent --zone=internal --add-port=67/udp
    check_success "serviço DHCP e porta 67/udp abertos"

    # Autorizar rede interna
    if ! firewall-cmd --permanent --zone=internal --list-sources | grep -qw "${REDE}"; then
      firewall-cmd --permanent --zone=internal --add-source="${REDE}"
      check_success "rede ${REDE} autorizada na zona internal"
    else
      log_msg "rede ${REDE} já autorizada na zona internal"
    fi

    # Se DNS local estiver ativo, abrir portas DNS
    if [ "$DNS_INSTALADO" = "true" ]; then
      firewall-cmd --permanent --zone=internal --add-service=dns
      firewall-cmd --permanent --zone=internal --add-port=53/tcp
      firewall-cmd --permanent --zone=internal --add-port=53/udp
      check_success "serviço DNS e portas 53 abertas"
    fi

    # Recarregar regras
    firewall-cmd --reload
    check_success "reload do firewall"

    log_msg "Firewall configurado para DHCP (sem NAT)"
    echo "Firewall pronto: DHCP liberado na zona internal"
  else
    log_msg "AVISO: firewalld não está ativo – verificar regras manualmente"
    echo "AVISO: Sem firewalld, abra porta 67/udp (e 53 se DNS) manualmente no iptables."
  fi

  echo ""
  read -p "pressione ENTER para continuar..."
fi




# PASSO 14: Configurar SELinux
log_msg "passo 14: configurando SELinux..."
echo -e "\n==========================\n=== CONFIGURACAO SELINUX ===\n==========================\n"

# Verificar status do SELinux
SELINUX_STATUS=$(getenforce 2>/dev/null || echo "Disabled")
log_msg "status atual do SELinux: $SELINUX_STATUS"

if [ "$SELINUX_STATUS" != "Disabled" ]; then
  echo "SELinux esta ativo no modo: $SELINUX_STATUS"
  echo ""
  
  # Configurar politicas para Kea DHCP
  log_msg "configurando politicas SELinux para Kea DHCP..."
  
  # Verificar se semanage esta instalado
  if ! command -v semanage >/dev/null 2>&1; then
    log_msg "instalando ferramentas SELinux (policycoreutils-python-utils)..."
    dnf install -y policycoreutils-python-utils >>"$LOG_FILE" 2>&1
    check_success "instalacao de ferramentas SELinux"
  fi
  
  # Permitir que Kea DHCP leia arquivos de configuracao
  semanage fcontext -a -t dhcpd_etc_t "/etc/kea(/.*)?" 2>>"$LOG_FILE" || log_msg "contexto ja existe"
  restorecon -R -v /etc/kea >>"$LOG_FILE" 2>&1
  
  # Permitir que Kea DHCP escreva logs
  semanage fcontext -a -t dhcpd_var_run_t "/var/log/kea(/.*)?" 2>>"$LOG_FILE" || log_msg "contexto ja existe"
  restorecon -R -v /var/log/kea >>"$LOG_FILE" 2>&1
  
  # Permitir que Kea DHCP gerencie leases
  semanage fcontext -a -t dhcpd_state_t "/var/lib/kea(/.*)?" 2>>"$LOG_FILE" || log_msg "contexto ja existe"
  restorecon -R -v /var/lib/kea >>"$LOG_FILE" 2>&1
  
  check_success "configuracao de politicas SELinux para Kea DHCP"
  
  log_msg "SELinux configurado com sucesso"
  echo "SELinux configurado para Kea DHCP"
else
  log_msg "SELinux esta desativado - nenhuma configuracao necessaria"
  echo "SELinux esta desativado."
  echo "AVISO: Para maior seguranca, considere ativar o SELinux em modo enforcing."
fi

echo ""
read -p "pressione ENTER para continuar..."



# PASSO 15: Configurar Fail2ban para SSH e DNS
log_msg "passo 15: configurando Fail2ban..."
echo -e "\n=============================\n=== CONFIGURACAO FAIL2BAN ===\n=============================\n"

# Verificar se SSH está ativo
if systemctl is-active --quiet sshd; then
  echo "SSH detectado. Fail2ban protegera tentativas de login."
  echo ""
  
  # Instalar EPEL e Fail2ban, se necessário
  # TESTE     dnf install -y epel-release >>"$LOG_FILE" 2>&1
  if ! rpm -q epel-release >/dev/null 2>&1; then
    log_msg "instalando repositório EPEL..."
    dnf install -y epel-release >>"$LOG_FILE" 2>&1
    check_success "instalacao do EPEL"
  fi
  
  if ! rpm -q fail2ban >/dev/null 2>&1; then
    log_msg "instalando Fail2ban..."
    dnf install -y fail2ban fail2ban-firewalld >>"$LOG_FILE" 2>&1
    check_success "instalacao do Fail2ban"
  else
    log_msg "Fail2ban já está instalado"
  fi
  
  # Criar configuração local
  cat > /etc/fail2ban/jail.local << 'EOF'
[DEFAULT]
bantime  = 3600
findtime = 600
maxretry = 5
banaction = firewallcmd-ipset

[sshd]
enabled  = true
port     = ssh
logpath  = /var/log/secure
maxretry = 3

# Se DNS estiver em uso, proteger queries suspeitas
[dns]
enabled = true
port    = domain,953
filter  = named-refused
logpath = /var/log/messages
EOF
  check_success "configuracao do jail.local"
  
  # Habilitar e iniciar serviço
  systemctl enable fail2ban >>"$LOG_FILE" 2>&1
  systemctl start fail2ban  >>"$LOG_FILE" 2>&1
  check_success "inicio do serviço Fail2ban"
  
  log_msg "Fail2ban configurado com sucesso"

else
  log_msg "SSH não está ativo. Fail2ban não será configurado."
fi

echo ""
read -p "pressione ENTER para continuar..."



# passo 16: verificacao final
echo ""
log_msg "=== verificacao final ==="

# Verificar serviço Kea DHCP
log_msg "status do serviço kea-dhcp4:"
if systemctl is-active --quiet kea-dhcp4; then
    echo "kea-dhcp4: ativo" | tee -a "$LOG_FILE"
else
    echo "kea-dhcp4: inativo" | tee -a "$LOG_FILE"
fi

# Verificar configuração da interface interna
log_msg "configuracao da interface $INTERFACE_INTERNA:"
nmcli -g GENERAL.IP4.ADDRESS connection show "$INTERFACE_INTERNA" | tee -a "$LOG_FILE"

# Se NAT habilitado, verificar forwarding e NAT
if [ "$HABILITAR_NAT" = "yes" ]; then
    log_msg "verificando IP forwarding:"
    sysctl net.ipv4.ip_forward | tee -a "$LOG_FILE"

    log_msg "verificando regras de NAT e zonas:"
    if systemctl is-active --quiet firewalld; then
        echo "ZONA external:" | tee -a "$LOG_FILE"
        firewall-cmd --zone=external --list-all | tee -a "$LOG_FILE"
        echo "ZONA internal:" | tee -a "$LOG_FILE"
        firewall-cmd --zone=internal --list-all | tee -a "$LOG_FILE"
    else
        iptables -t nat -L POSTROUTING -n -v | tee -a "$LOG_FILE"
    fi
fi

# Verificar logs do Kea DHCP
log_msg "testando logs do kea-dhcp4:"
if [ -f /var/log/kea/kea-dhcp4.log ]; then
    echo "Últimas 5 linhas de /var/log/kea/kea-dhcp4.log:" | tee -a "$LOG_FILE"
    tail -n 5 /var/log/kea/kea-dhcp4.log | tee -a "$LOG_FILE"
else
    log_msg "erro: log do kea-dhcp4 nao encontrado"
fi

# Verificar status do SELinux
log_msg "verificando status do SELinux:"
SELINUX_STATUS=$(getenforce 2>/dev/null || echo "Disabled")
echo "SELinux: $SELINUX_STATUS" | tee -a "$LOG_FILE"

# Verificar status do Fail2ban (se instalado)
if command -v fail2ban-client >/dev/null 2>&1; then
    log_msg "verificando status do Fail2ban:"
    fail2ban-client status | tee -a "$LOG_FILE"
fi

# Resumo final
echo -e "\n=== configuracao concluida ===\n"
echo "Servidor DHCP configurado com sucesso!"
echo "rede:            $REDE"
echo "pool DHCP:       $POOL_INICIO - $POOL_FIM"
echo "gateway:         ${GATEWAY:-nenhum}"
echo "DNS primario:    ${IP_DNS1:-nenhum}"
echo "DNS secundario:  ${IP_DNS2:-nenhum}"
echo "IP do servidor:  $IP_DHCP"
echo "iface interna:   $INTERFACE_INTERNA"
echo "iface externa:   $INTERFACE_EXTERNA"
echo "NAT/Gateway:     $([ "$HABILITAR_NAT" = "yes" ] && echo "HABILITADO" || echo "DESABILITADO")"
echo ""
echo "Log completo em: $LOG_FILE"
echo "Para acompanhar o DHCP em tempo real: tail -f /var/log/kea/kea-dhcp4.log"
echo ""
echo "Proximos passos:"
echo "1. Configure clientes DHCP na rede interna"
echo "2. Monitore os logs para verificar atribuicoes de IP"
if [ "$HABILITAR_NAT" = "yes" ]; then
    echo "3. Teste conectividade com a internet nos clientes (ping 8.8.8.8)"
    echo "4. Verifique resolucao DNS nos clientes (ping google.com)"
else
    echo "3. Ajuste politicas de SELinux conforme necessario"
fi
echo ""
log_msg "=== script finalizado com sucesso ==="
