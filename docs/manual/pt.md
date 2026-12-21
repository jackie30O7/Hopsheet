# Guia do usuário do Hopsheet

O Hopsheet permite chegar rapidamente a qualquer pasta nas caixas de diálogo Abrir, Guardar e Descarregar. Fica na barra de menus.

## A barra lateral
- Sempre que aparece uma caixa de diálogo Abrir, Guardar ou Descarregar, surge uma barra lateral ao lado que a acompanha quando se move.
- **Janelas do Finder**: todas as pastas abertas neste momento no Finder.
- **Recentes**: pastas para onde saltou ou onde guardou, mais as pastas recentes do Finder.
- **Favoritos**: pastas que fixou por si.
- Clique numa pasta para levar a caixa de diálogo até lá.
- Passe o cursor sobre o **›** ao lado de uma pasta para percorrer as subpastas, nível a nível, e clique numa para saltar para lá.
- Clique com o botão direito numa pasta para a adicionar ou remover dos Favoritos, mudar o nome de um favorito, removê-la dos Recentes, defini-la como pasta inicial desta app ou ocultar a barra lateral nesta app.
- Arraste pastas do Finder para a barra lateral para as adicionar aos Favoritos.

## O menu do atalho
- Prima o atalho (⌃⌥F por omissão) para mostrar a mesma lista de pastas junto ao cursor, em qualquer app.
- Prima 1–9 para escolher uma das primeiras nove pastas. Mantenha ⌥ premida (⌥1–⌥9) para a abrir antes no Finder.
- Prima F para abrir Procurar pastas.
- Se não houver nenhuma caixa de diálogo aberta, a pasta abre no Finder.

## Procurar pastas
- Prima F no menu do atalho, escolha Procurar pastas… na barra de menus ou defina um atalho próprio em Ajustes → Geral.
- Escreva parte do nome de uma pasta. O Hopsheet procura nas janelas do Finder, nos Recentes, nos Favoritos e no Spotlight.
- Várias palavras funcionam em qualquer ordem (`proj 2026`). Use `/` para indicar uma pasta superior (`doc/rep`). As abreviaturas também funcionam (`dcm` encontra Documents).
- Os resultados são ordenados assim: favoritos (♥) → pastas com alcunhas → mais usadas → tudo o resto.
- ↑ ↓ escolhem um resultado. Return salta para lá. ⌥Return abre-o no Finder. ⌘1–⌘9 escolhem um resultado diretamente.
- Tab ou → entra na pasta selecionada; continue a escrever para filtrar as subpastas. ← ou Delete (com o campo vazio) recua um nível.
- ⌘C copia o caminho da pasta selecionada. ⌘E edita as alcunhas.
- Clique com o botão direito num resultado para editar ou limpar as alcunhas, adicioná-lo ou removê-lo dos Favoritos, copiar o caminho ou mostrá-lo no Finder.
- Clique fora da janela ou prima Esc para a fechar. Arraste os rebordos para mudar o tamanho; o tamanho e a posição ficam memorizados.

## Alcunhas
- Dê a qualquer pasta um ou mais nomes curtos (por exemplo, `wk` para a pasta de trabalho). Escreva uma alcunha em Procurar pastas e essa pasta aparece em primeiro lugar.
- Edite as alcunhas com ⌘E em Procurar pastas ou em Ajustes → Alcunhas. Separe várias alcunhas com vírgulas.

## Saltar para a janela do Finder
- Defina um segundo atalho em Ajustes → Geral. Leva a caixa de diálogo da frente diretamente para a janela do Finder que está à frente, sem menu.
- Opcional: ative “Clique numa janela do Finder para levar a caixa de diálogo até lá” e basta clicar em qualquer janela do Finder enquanto houver uma caixa de diálogo aberta.

## Botão na barra de ferramentas do Finder
- Adicione-o no assistente de configuração ou em Ajustes → Geral. O Finder reinicia uma vez para o mostrar.
- Clique nele em qualquer janela do Finder para adicionar a pasta atual aos Favoritos, copiar o caminho ou ir para uma pasta recente ou favorita (1–9 também funcionam aqui).

## Ícone na barra de menus
- Mostra as suas pastas e abre Procurar pastas, Ajustes, Permissões, Diagnóstico, Guia do usuário, Comunicar um erro, Procurar atualizações, Acerca, Histórico de versões e Encerrar.
- Largue pastas sobre o ícone para as adicionar aos Favoritos.

## Ajustes
- **Geral**: atalhos de teclado (clique e prima a nova combinação; Esc cancela, Delete desativa), idioma, abrir ao iniciar sessão, botão na barra de ferramentas do Finder, procura de atualizações.
- **Barra lateral**: mostrar ou ocultar a barra lateral, posição (esquerda ou direita), largura, que secções mostrar, quantas pastas recentes mostrar, apps onde a barra lateral fica oculta, pastas iniciais por app.
- **Favoritos**: adicionar, mudar o nome, reordenar e remover favoritos; arrastar pastas do Finder; exportá-los e importá-los (com as alcunhas) para os levar para outro Mac.
- **Alcunhas**: adicionar, editar e remover alcunhas de pastas.
- **Avançado**: velocidade do salto (escolha Lenta se as caixas de diálogo às vezes não saltam), clicar numa janela do Finder para saltar, memorizar as pastas onde guarda, repor a área de transferência depois do salto, limpar o histórico de recentes, voltar a mostrar pastas recentes removidas, repor todos os ajustes, desinstalar o Hopsheet.

## Pastas iniciais
- Faça com que a caixa de diálogo de uma app abra sempre numa pasta à sua escolha, como as transferências do Safari. Clique com o botão direito numa pasta da barra lateral enquanto a caixa de diálogo dessa app está aberta. Faça a gestão em Ajustes → Barra lateral.

## Permissões
- **Acessibilidade** (obrigatória): para ver as caixas de diálogo Abrir/Guardar e escrever nelas o caminho da pasta.
- **Automação → Finder** (obrigatória): para saber que pastas mostram as janelas do Finder.
- O **botão na barra de ferramentas do Finder** e **abrir ao iniciar sessão** são opcionais.
- Ícone na barra de menus → Permissões… volta a abrir o assistente de configuração a qualquer momento.

## Atualizações
- Procurar atualizações… procura uma nova versão no GitHub. O Hopsheet também pode verificar uma vez por dia (Ajustes → Geral). As atualizações são descarregadas, a assinatura é verificada, a app é substituída e reaberta.
- Histórico de versões lista as alterações de cada versão.

## Problemas
- Abra uma caixa de diálogo Guardar, depois ícone na barra de menus → Diagnóstico… → Copiar, e cole num relatório de erro (ícone na barra de menus → Comunicar um erro…).
- Funciona com qualquer método de introdução ou disposição de teclado, incluindo zhuyin, japonês, russo e árabe.
- Desinstalar: Ajustes → Avançado → Desinstalar o Hopsheet… remove o botão da barra de ferramentas, o elemento de início de sessão e os ficheiros auxiliares, e depois move o Hopsheet para o Lixo.
