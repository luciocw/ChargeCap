# Teste o Brizza Care

Obrigado por ajudar! O Brizza Care está em fase de testes (beta). Leva uns 10 minutos.

## 1. Instale

1. Baixe o arquivo `.zip` mais recente em **[Releases](../../releases)**.
2. Dê dois cliques no `.zip` e arraste o **Brizza Care** para a pasta **Aplicativos**.
3. Libere o app no macOS (só na primeira vez). O mais rápido: abra o **Terminal** e cole

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Brizza Care.app"
   ```

   Outros jeitos, sem Terminal, estão no [README](README.md#liberar-o-app-no-macos).
4. Abra o Brizza Care e siga as boas-vindas. Ele pede sua senha uma vez para ativar o serviço.

O app fica na **barra de menus**, no alto da tela, perto do relógio.

## 2. Teste

| | O que fazer | O que deve acontecer |
| --- | --- | --- |
| 1 | Abra o app pela barra de menus › **Abrir o Brizza Care** | A janela abre sem aviso amarelo no topo |
| 2 | **Scan inteligente › Escanear** | Termina em menos de 1 minuto e mostra 3 cartões |
| 3 | **Resolver** | Mostra quanto foi liberado |
| 4 | **Histórico › Desfazer** na limpeza que acabou de fazer | Os arquivos que foram para a Lixeira voltam |
| 5 | **Monitor** | Números parecidos com os do Monitor de Atividade |
| 6 | **Desinstalador** com um app que você não usa | O app e as sobras saem |
| 7 | Só em MacBook: **Bateria**, limite em 80% | Na tomada, para de carregar em 80% |

## 3. Conte como foi

Abra uma **[issue](../../issues/new/choose)** (precisa de conta no GitHub, é grátis): **Algo deu errado** ou **Ideia ou sugestão**. Prints ajudam muito.

## Para remover

**Ajustes › Remover o serviço do Brizza Care** e depois apague o app da pasta Aplicativos.

## É seguro?

O Brizza Care só mexe em pastas listadas nas regras de limpeza, nunca em arquivos do macOS, e quase tudo vai para a Lixeira antes de sumir. Ainda assim, é uma versão de teste: tenha um backup do Time Machine em dia.
