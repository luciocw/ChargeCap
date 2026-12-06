# Identidade visual do Brizza Care

Arquivos oficiais da marca. Cada peça existe em SVG (para editar e ampliar sem perder qualidade) e em PNG (para usar direto).

| Arquivo | Uso |
| --- | --- |
| `simbolo.svg` / `simbolo.png` / `simbolo-1024.png` | O símbolo: coração com raio sobre o verde-água, no formato de ícone do macOS |
| `logo-horizontal-claro.svg` / `.png` | Símbolo + nome, para fundos claros |
| `logo-horizontal-escuro.svg` / `.png` | Símbolo + nome, para fundos escuros |
| `banner.svg` / `.png` (1280 × 400) | Topo do README |
| `social-preview.svg` / `.png` (1280 × 640) | Imagem que aparece ao compartilhar o link do repositório |

O ícone do app fica em `Support/AppIcon/` (`AppIcon.svg` e o `AppIcon.iconset`, gerados a partir do mesmo desenho).

## Cores

| Nome | Hex | Uso |
| --- | --- | --- |
| Verde-água | `#5ED6C4` | Cor da marca, botões principais, barra lateral |
| Preto | `#0F1F1C` | Textos, símbolo, faixas de destaque |
| Amarelo | `#FFC21A` | O raio do símbolo e o limite da bateria |
| Coral | `#FF7A59` | Cartões de saúde e avisos suaves |
| Fundo claro | `#F7FBFA` | Área de conteúdo no modo claro |
| Fundo escuro | `#0B1715` | Área de conteúdo no modo escuro |

## Tipografia

Inter: Extra Bold (800) no nome e nos títulos, Medium (500) nos textos. No app, a fonte do sistema (SF Pro) faz esse papel.

## Nome

- **Brizza Care** no app e no ícone.
- **Brizza Care for Mac** em textos de divulgação. A Apple não aceita "Mac" dentro do nome de apps de terceiros, só "for Mac" no fim.

## Como gerar os PNGs de novo

```bash
cd docs/brand
for f in simbolo logo-horizontal-claro logo-horizontal-escuro banner social-preview; do
  rsvg-convert "$f.svg" -o "$f.png"
done
rsvg-convert -w 1024 -h 1024 simbolo.svg -o simbolo-1024.png
```
