# MacCare

Cuida do seu Mac: libera espaço, remove apps por completo, mostra como o Mac está e protege a bateria. Feito para qualquer pessoa: na maior parte do tempo, basta tocar em **Escanear** e depois em **Resolver**.

> Nome provisório. O MacCare nasceu do **ChargeCap**, o limitador de carga da bateria, que agora é o módulo **Bateria** do app.

## O que ele faz

| Tela | O que resolve |
| --- | --- |
| **Scan inteligente** | Confere limpeza, segurança e saúde de uma vez. O botão **Resolver** aplica só o que é seguro. |
| **Limpeza** | Arquivos temporários de apps, registros antigos, sobras do Xcode, cache do npm, anexos do Mail, downloads antigos e Lixeira. Também acha **arquivos grandes** e **arquivos repetidos**. |
| **Mapa do disco** | Mostra, pasta por pasta, o que ocupa espaço na sua pasta pessoal. |
| **Desinstalador** | Remove o app e as sobras dele (preferências, caches, dados). Acha sobras de apps que você já apagou. |
| **Monitor** | Processador, memória, disco, rede, temperatura e ventoinha, ao vivo. |
| **Inicialização** | Liga e desliga o que abre sozinho com o Mac. Desligar não apaga nada. |
| **Manutenção** | Consertos com um toque: renovar a conexão com sites (DNS), refazer a busca do Spotlight, liberar cópias locais do Time Machine, liberar memória, consertar o menu "Abrir com", renovar miniaturas e verificar o disco. |
| **Segurança** | Confere FileVault, firewall, Gatekeeper, proteção do sistema (SIP), antivírus do macOS (XProtect) e o último backup do Time Machine. |
| **Bateria** | Limite de carga (80%, 90% ou personalizado), carga única até 100%, modo repouso, calibração guiada e saúde da bateria. Só aparece em Macs com bateria. |
| **Histórico** | Tudo o que o app fez, com **Desfazer**. |
| **Barra de menus** | Onde o app mora, em segundo plano: monitor resumido, controles da bateria, **Liberar espaço agora**, Ajustes e o atalho para a janela completa. |
| **Cuidado automático** | Limpeza semanal só com itens seguros e um resumo semanal por notificação (em Ajustes, opcionais). |

### Como o app protege você

- **Nada é apagado sem você ver.** Cada limpeza mostra a lista antes; o que não é obviamente seguro vem desmarcado com a etiqueta **Revise**.
- **Quase tudo vai para a Lixeira** e volta pelo **Histórico**. Só temporários e registros (que os apps recriam) são apagados de vez.
- **Itens do sistema** removidos ficam 7 dias numa quarentena antes de sumir, e também voltam pelo Histórico.
- **Regras fechadas:** o app só mexe nas pastas listadas nas regras de limpeza. Pastas do macOS (`/System`, `/usr`, itens `com.apple.*`) nunca são tocadas, mesmo se alguém pedir.
- **Detalhes técnicos escondidos, não bloqueados:** cada tela tem **Mostrar detalhes** com caminhos e números técnicos. Dá para deixar sempre aberto em Ajustes.

## Requisitos

| | MacBook Intel | Mac Apple Silicon (M1, M2…) |
| --- | --- | --- |
| macOS | 13 (Ventura) ou mais recente | 13 (Ventura) ou mais recente |
| Limpeza, Monitor, Desinstalador e o resto | Sim | Sim |
| Limite de carga da bateria | Sim (testado no MacBook Pro 2017) | **Beta**: funciona como o AlDente, mas ainda não foi testado num MacBook Apple Silicon |

Em Macs sem bateria (Mac mini, iMac, Mac Studio) a tela Bateria não aparece.

## Instalação

### Opção 1: baixar pronto (recomendado)

1. Abra a página **[Releases](../../releases)** deste repositório e baixe o arquivo `MacCare-….zip` da versão mais recente.
2. Dê dois cliques no `.zip`. Arraste o **MacCare** para a pasta **Aplicativos**.
3. Abra o MacCare. Siga [Liberar o app no macOS](#liberar-o-app-no-macos) abaixo (só na primeira vez).

### Liberar o app no macOS

Na primeira abertura o macOS mostra um aviso como **"O MacCare não pode ser aberto porque a Apple não pôde verificar a presença de software malicioso"** (ou **"…não foi possível verificar o desenvolvedor"**). É esperado: o app ainda não é assinado por uma conta de desenvolvedor da Apple. Libere de um dos jeitos abaixo; só é preciso uma vez.

**Jeito 1: pelos Ajustes do Sistema**

1. Clique em **OK** no aviso.
2. Abra **Ajustes do Sistema › Privacidade e Segurança** e role até o fim.
3. Ao lado de *"O MacCare foi bloqueado…"*, clique em **Abrir Mesmo Assim** e digite sua senha.
4. Abra o MacCare de novo e, se aparecer outro aviso, clique em **Abrir**.

**Jeito 2: pelo Finder**

Em **Aplicativos**, clique no MacCare com o botão direito (ou Control + clique), escolha **Abrir** e confirme **Abrir** no aviso. Nas versões mais novas do macOS esse atalho pode não aparecer; aí use o jeito 1 ou o 3.

**Jeito 3: pelo Terminal**

Tira a marca de "baixado da internet" que o navegador coloca no app:

```bash
xattr -dr com.apple.quarantine /Applications/MacCare.app
```

Depois é só abrir o app normalmente.

> Quem compila o app no próprio Mac (opção 2) não vê esse aviso.

### Opção 2: compilar no próprio Mac

```bash
xcode-select --install          # ferramentas da Apple, uma vez só
git clone https://github.com/luciocw/ChargeCap.git maccare
cd maccare
./scripts/build-app.sh           # cria dist/MacCare.app
```

Para um app que funciona em Intel e Apple Silicon: `UNIVERSAL=1 ./scripts/build-app.sh`.

## Primeiros passos

Ao abrir pela primeira vez, as boas-vindas pedem duas coisas (dá para pular e fazer depois em **Ajustes**):

1. **Acesso Total ao Disco.** Sem ele, o macOS esconde algumas pastas (como os anexos do Mail) e a limpeza fica pela metade. O botão abre o lugar certo: ligue a chave ao lado do MacCare.
2. **Ativar o serviço do MacCare.** O macOS pede sua senha **uma única vez**. O serviço protege a bateria e faz as limpezas e consertos que mexem em pastas do sistema.

Depois disso:

- **Uso do dia a dia:** abra o MacCare, toque em **Escanear** e depois em **Resolver**.
- **Sem abrir a janela:** clique no ícone do MacCare na barra de menus (no alto da tela) e toque em **Liberar espaço agora**.
- O MacCare mora na **barra de menus** e trabalha em segundo plano, sem ícone no Dock. A janela completa abre em **Abrir o MacCare** na barra de menus; fechar a janela não fecha o app. Para sair, use **Sair** na barra de menus.
- Prefere o ícone no Dock? Ligue em **Ajustes › Mostrar o MacCare no Dock**.
- Ao terminar as boas-vindas, o MacCare passa a abrir sozinho quando o Mac liga (dá para desligar em **Ajustes**).

### Vindo do ChargeCap 1.0?

É só abrir o MacCare e ativar o serviço. Ele migra as suas configurações de bateria, remove o serviço antigo (`chargecapd`) e continua de onde parou. A versão anterior continua disponível na branch `release/chargecap-1.0`.

## Bateria

- **80%**: recomendado se o Mac fica a maior parte do tempo na tomada.
- **90%**: equilíbrio entre autonomia e vida útil.
- **100%**: carga completa, sem proteção.
- **Carregar até 100% uma vez**: carrega até o fim e depois volta ao limite. O pedido vale por 24 horas.
- **Modo repouso** e **calibração guiada** ficam em **Mais opções**.

Recomendado: desligue o **Carregamento otimizado** do macOS (Ajustes do Sistema › Bateria › Saúde da Bateria), que pode atrapalhar o limite. A tela Bateria tem um atalho.

Nos Macs Apple Silicon com macOS 26.4 ou mais recente, o próprio macOS também oferece limite de carga em Ajustes › Bateria. Use um ou outro, não os dois.

## Desinstalar

Em **Ajustes › Remover o serviço do MacCare** e depois apague o app. Ou pelo Terminal:

```bash
sudo ./scripts/uninstall-service.sh
```

A bateria volta a carregar até 100%, os itens de inicialização que o app desligou voltam ao lugar e os arquivos do serviço são apagados.

## Distribuição: como outras pessoas baixam o app

O GitHub monta o app sozinho:

- **A cada pull request**, o CI compila, roda os testes e guarda o `.zip` do app em **Actions › (a execução) › Artifacts** por 14 dias, para teste.
- **Ao publicar uma versão** em **Releases › Draft a new release** (crie uma tag como `v2.0.0` e clique em **Publish release**), o workflow `Release` monta o app universal e anexa o `.zip` à página da versão. É esse arquivo que as pessoas baixam.

Para o app abrir **sem o aviso** do macOS, é preciso uma conta no **Apple Developer Program** (US$ 99 por ano), assinatura **Developer ID** e **notarização**. O build já está separado para receber isso: basta adicionar o certificado e as credenciais como *secrets* do repositório e incluir os passos `codesign` e `notarytool` no workflow de release.

## Como funciona (parte técnica)

```
┌────────────────────────┐      XPC (ações fixas)      ┌──────────────────────────┐
│ MacCare.app            │ ──────────────────────────▶ │ maccare-helper (root)    │
│ janela + barra de menus│                             │ launchd, ciclo de 5 s    │
│ roda como usuário      │ ── settings.json ─────────▶ │ bateria: SMC             │
│                        │ ◀── status.json ─────────── │ sistema: política        │
└────────────────────────┘                             └──────────────────────────┘
       /Library/Application Support/MacCare/  (root:admin, 775)
```

- **App** (`Sources/MacCareApp`): SwiftUI, sem privilégios. Faz tudo o que é da pasta do usuário direto (limpeza, Lixeira, desinstalar apps arrastados para Aplicativos, itens de inicialização do usuário, monitor, segurança).
- **Serviço** (`Sources/MacCareHelper`): roda como root via launchd. Mantém o limite de carga e atende pelo XPC só cinco ações fixas: remover itens de sistema, restaurar da quarentena, rodar uma rotina de manutenção da lista, ligar ou desligar um item de inicialização de `/Library`. Aceita conexões só do app MacCare (conferindo a assinatura) e de usuários administradores. Todo caminho passa pela `PrivilegedPathPolicy` antes de qualquer coisa.
- **Bateria**: nos Intel, grava o teto de carga na chave `BCLM` da SMC. Nos Apple Silicon (beta), liga e desliga a carga pelas chaves `CHTE` ou `CH0B`/`CH0C`, com 2 pontos de folga para não ficar alternando.
- **Núcleo** (`Sources/MacCareCore` e `Sources/ChargeCapCore`): regras de limpeza, política de caminhos, desinstalador, inicialização, manutenção, segurança, monitor, histórico e regras de carga. Não dependem do sistema e são cobertos por testes.

### Estrutura

```
Sources/
  MacCareApp/       app SwiftUI (uma pasta por tela + Services e Shared)
  MacCareHelper/    serviço root: bateria, XPC, quarentena
  MacCareCore/      regras do app, testáveis
  ChargeCapCore/    regras da bateria (o antigo ChargeCap), testáveis
  CSMC/             acesso à SMC em C via IOKit
Tests/              testes das regras
Support/            Info.plist, plist do launchd, ícone
scripts/            build, instalação e remoção do serviço
docs/               checklist de testes manuais
```

### Arquivos instalados

| Caminho | O que é |
| --- | --- |
| `/Library/PrivilegedHelperTools/maccare-helper` | Serviço |
| `/Library/LaunchDaemons/com.luciocw.maccare.helper.plist` | Inicia o serviço com o Mac |
| `/Library/Application Support/MacCare/` | Configurações e status da bateria, quarentena e itens desativados |
| `~/Library/Application Support/MacCare/` | Histórico e itens de inicialização do usuário desativados |
| `/var/log/maccare-helper.log` | Log do serviço |

### Desenvolvimento

```bash
swift build      # compila tudo
swift test       # roda os testes das regras
tail -f /var/log/maccare-helper.log   # ver o serviço trabalhando
```

Antes de juntar uma mudança na `main`, rode o [checklist de testes manuais](docs/CHECKLIST-TESTES.md) nos dois Macs.

## Limitações conhecidas

- **Assinatura local (ad-hoc):** abre com o aviso do macOS até existir uma conta Apple Developer (veja Distribuição).
- **Bateria em Apple Silicon** ainda não foi testada num MacBook de verdade. Com o Mac desligado ou em repouso, quem manda é o próprio macOS.
- A limpeza automática semanal só roda com o app aberto (ele fica na barra de menus).
- Widgets e ações no app Atalhos precisam de um projeto do Xcode e ficaram para uma próxima etapa.

## Aviso

O MacCare grava no controlador de energia do Mac e remove arquivos que você aprovar. Os mesmos mecanismos são usados por apps conhecidos como o AlDente e o CleanMyMac, mas use por sua conta e risco.
