# Acompanhamento 4 Meses - site das pacientes

Site estático (pasta `docs/`, publicado pelo GitHub Pages) ligado a uma base de dados Supabase alojada na UE.

- `docs/index.html` - a app (pacientes e nutricionista).
- `docs/config.js` - endereço e chave pública do Supabase.
- `sql/1-esquema.sql` - tabelas, regras de acesso e ficheiros. Corre-se uma vez.
- `sql/2-dados-iniciais.sql` - email da nutricionista, receitas do site e kit de materiais.

Login com email e palavra-passe. A nutricionista cria o acesso no separador Pacientes e envia a mensagem de boas-vindas manualmente. Não há emails automáticos.
Cada alteração enviada para este repositório fica online para todas as pacientes em 1 a 2 minutos, sem mexer nos dados.
