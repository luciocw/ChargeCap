# ChargeCap

Limitador de carga da bateria para **MacBooks Intel**, no estilo do AlDente, com uma interface pensada para qualquer pessoa.

Deixar o MacBook sempre em 100% na tomada desgasta a bateria mais rápido. O ChargeCap faz o Mac parar de carregar no limite que você escolher (80% por padrão) e passar a usar a energia da tomada direto.

> Feito e testado para o **MacBook Pro 2017 (Intel)**. Nos Macs com chip Apple (M1 ou mais novo) e macOS 26.4 ou mais recente, o próprio macOS já tem essa função em Ajustes > Bateria.

## O que ele faz

| Função | Onde fica |
| --- | --- |
| Limite de carga em 80%, 90% ou 100% | Tela principal |
| Carregar até 100% uma vez, válido até o dia seguinte (antes de uma viagem, por exemplo) | Tela principal |
| Saúde da bateria, ciclos usados (ex.: "412 de 1.000") e temperatura | Tela principal |
| Ícone na barra de menus com a carga e uma marca no limite | Barra de menus |
| Notificações: carga completa, saúde abaixo de 80%, bateria quente, proteção parada, etapas da calibração | Automático |
| Limite personalizado (50% a 100%) | Mais opções |
| Modo repouso: depois de atingir o limite, só recarrega abaixo de um valor | Mais opções |
| Calibração guiada da bateria, com lembrete mensal | Mais opções |
| Pausar a proteção, abrir ao iniciar o Mac, desinstalar | Mais opções |

O limite continua valendo com o app fechado e depois de reiniciar o Mac.

**Não faz** (de propósito): descarregar até o limite com o carregador ligado no uso do dia a dia. Nos MacBooks Intel, se a bateria estiver acima do limite, ela fica parada ali até você usar o Mac fora da tomada. A única exceção é a calibração, que pode tentar isso de forma experimental (veja abaixo).

## Requisitos

- MacBook com processador Intel
- macOS 13 (Ventura) ou mais recente. No MacBook Pro 2017, atualize para a última versão do Ventura (13.7.x) antes de compilar.
- Ferramentas de linha de comando da Apple, para compilar (instruções abaixo)

## Instalação

### 1. Instalar as ferramentas da Apple (uma vez só)

Abra o **Terminal** e rode:

```bash
xcode-select --install
```

Clique em **Instalar** na janela que aparecer e espere terminar.

### 2. Baixar e compilar

```bash
git clone <endereço-deste-repositório> chargecap
cd chargecap
./scripts/build-app.sh
```

Se compilar **no próprio MacBook Intel**, o comando acima basta. Se compilar num Mac com chip Apple (M1/M2…) para levar ao MacBook, use:

```bash
ARCH=x86_64 ./scripts/build-app.sh
```

O app fica em `dist/ChargeCap.app`.

### 3. Abrir

1. Arraste `ChargeCap.app` para a pasta **Aplicativos**.
2. Abra o app. Um ícone de bateria aparece na barra de menus (no alto da tela, à direita).
3. Na primeira vez, uma janela de boas-vindas mostra onde fica o ícone. Clique em **Ativar proteção agora**; o macOS pede sua senha uma única vez.
4. Se o macOS perguntar, permita as notificações do ChargeCap.

Pronto. A partir daí o Mac para de carregar em 80%.

### 4. Recomendado: desligar o "Carregamento otimizado"

O recurso do macOS pode atrapalhar o limite. Desligue em **Ajustes do Sistema > Bateria > Saúde da Bateria (ⓘ) > Carregamento otimizado**. O app tem um atalho para abrir essa tela.

## Como usar

- **80%** — recomendado se o Mac fica a maior parte do tempo na tomada.
- **90%** — equilíbrio entre autonomia e vida útil.
- **100%** — carga completa sempre, sem proteção.
- **Carregar até 100% agora** — carrega até o fim uma vez e depois volta ao seu limite sozinho. Se não encher em 24 horas (por exemplo, porque o Mac ficou fora da tomada), o pedido expira.

### Calibração

Com o tempo, o percentual mostrado pode ficar impreciso, principalmente com a bateria sempre parada em 80%. A calibração não melhora a saúde da bateria; ela só acerta esse número. Faça no máximo uma vez por mês (o app lembra).

Em **Mais opções > Calibrar bateria**:

1. A bateria desce até 15%. Com **"Tentar descer sem tirar o cabo"** ligado, o app tenta fazer o Mac usar a bateria mesmo na tomada. Se em 2 minutos isso não funcionar no seu Mac, ele pede para você tirar o cabo.
2. Ao chegar em 15%, o app avisa "Pode ligar na tomada" e carrega até 100%.
3. Mantém 100% por 1 hora na tomada e volta sozinho ao seu limite.

Uma calibração parada por mais de 3 dias é cancelada automaticamente.

Frases de status:

| Frase | Significa |
| --- | --- |
| Carregando até 80% | Na tomada, carregando até o limite |
| Pausado em 80% | Chegou ao limite; o Mac usa a tomada sem gastar a bateria |
| Em repouso | Modo repouso ligado; só volta a carregar abaixo do valor escolhido |
| Carregando até 100% | Carga completa única em andamento |
| Usando a bateria | Fora da tomada |
| Proteção pausada | Você desligou a proteção; o Mac carrega até 100% |
| Tire o cabo | Calibração: use o Mac fora da tomada até 15% |
| Calibrando: descendo / carregando / quase lá | Etapas da calibração |
| Ligue na tomada | Calibração esperando o cabo para continuar |

## Desinstalar

No app: **Mais opções > Remover a proteção do Mac**. Ou pelo Terminal:

```bash
sudo ./scripts/uninstall-service.sh
```

Isso para o serviço, devolve o Mac à carga até 100% e apaga os arquivos. Depois é só apagar o `ChargeCap.app`.

## Como funciona (parte técnica)

```
┌──────────────────────┐   settings.json   ┌───────────────────────┐   BCLM   ┌─────┐
│ ChargeCap.app        │ ────────────────▶ │ chargecapd (root)     │ ───────▶ │ SMC │
│ barra de menus,      │                   │ serviço do launchd,   │          └─────┘
│ roda como usuário    │ ◀──────────────── │ ciclo a cada 5 s      │
└──────────────────────┘    status.json    └───────────────────────┘
        /Library/Application Support/ChargeCap/  (root:admin, 775)
```

- **SMC** (System Management Controller) é o chip que controla a carga. Nos MacBooks Intel, a chave `BCLM` define o teto de carga em percentual. A chave `CH0I` faz o Mac ignorar o carregador; ela só é usada na calibração e o serviço desliga sempre que sai. Gravar na SMC exige root, por isso existe o serviço `chargecapd`.
- O **app** não tem privilégios. Ele grava as escolhas em `settings.json`, lê o estado em `status.json` e dispara as notificações (regra em `AlertEvaluator`).
- O **serviço** lê a bateria (APIs públicas `IOPowerSources` e `AppleSmartBattery`), decide o teto pela regra em `ChargePolicy` e grava na SMC só quando o valor muda. Se o macOS sobrescrever o valor, o próximo ciclo corrige.
- O **modo repouso** baixa o teto temporariamente para o ponto de recarga quando a bateria chega ao limite. Assim ela não fica dando recargas de 1–2%.

### Estrutura

```
Sources/
  ChargeCapCore/     regras (ChargePolicy, calibração, AlertEvaluator), modelos e JSON — sem dependência do sistema
  CSMC/              acesso à SMC em C via IOKit
  ChargeCapDaemon/   serviço root: loop de controle, leitura da bateria, cliente SMC
  ChargeCapApp/      app SwiftUI de barra de menus
Tests/ChargeCapCoreTests/  testes da regra de carga, da calibração, dos avisos e dos arquivos
Support/             Info.plist, plist do launchd e ícone do app (AppIcon.svg + iconset)
scripts/             build, instalação e remoção do serviço
```

### Arquivos instalados

| Caminho | O que é |
| --- | --- |
| `/Library/PrivilegedHelperTools/chargecapd` | Serviço |
| `/Library/LaunchDaemons/com.luciocw.chargecap.daemon.plist` | Inicia o serviço com o Mac |
| `/Library/Application Support/ChargeCap/` | `settings.json` e `status.json` |
| `/var/log/chargecapd.log` | Log do serviço |

### Desenvolvimento

```bash
swift build      # compila tudo
swift test       # roda os testes da regra de carga
```

Para ver o serviço trabalhando:

```bash
tail -f /var/log/chargecapd.log
cat "/Library/Application Support/ChargeCap/status.json"
```

## Limitações conhecidas

- Com o Mac **desligado ou em repouso**, quem manda é a SMC. O teto gravado normalmente continua valendo, mas não há garantia.
- Assim como o macOS, o Mac pode de vez em quando carregar até 100% para recalibrar a leitura da bateria.
- O app é assinado só localmente (ad-hoc). Para distribuir para outras pessoas seria preciso uma conta de desenvolvedor Apple e notarização.

## Aviso

O ChargeCap grava diretamente no controlador de energia do Mac. É o mesmo mecanismo usado por apps conhecidos como o AlDente, mas use por sua conta e risco.
