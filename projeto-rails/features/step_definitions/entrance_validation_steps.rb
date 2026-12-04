Dado('que existem os seguintes alunos registrados:') do |tabela|
  tabela.hashes.each do |linha|
    usuario_aceitacao(linha.fetch('identificação')).update!(saldo: linha.fetch('saldo').tr(',', '.').to_d)
  end
end

Dado('que o aluno apresenta a identificação {string}') do |matricula|
  @aluno = Usuario.find(matricula)
  catraca = catraca_aceitacao('04')
  enviar_aceitacao(:post, operator_ponto_configuracao_path,
                   restaurante_id: catraca.restaurante_id, catraca_id: catraca.id)
end

Quando('leio a identificação do aluno e verifico seu saldo') do
  enviar_aceitacao(:post, operator_processar_leitura_path, matricula: @aluno.matricula, modo: 'normal')
  expect(page.status_code).to eq(200)
  @leitura = JSON.parse(page.body)
  @acesso = @aluno.acessos.find(@leitura.fetch('acesso_id'))
end

Então('devo enviar o comando de liberação para a catraca') do
  expect(@leitura).to include('autorizado' => true)
  expect(@leitura.fetch('autorizacao')).to be_present
  expect(@acesso.status).to eq('pendente')
end

Então('não devo enviar o comando de liberação para a catraca') do
  expect(@leitura).to include('autorizado' => false, 'autorizacao' => nil, 'motivo' => 'saldo_insuficiente')
  expect(@acesso.status).to eq('bloqueado')
end

Quando('o aluno passa pela catraca') do
  step 'leio a identificação do aluno e verifico seu saldo' unless @leitura
  enviar_aceitacao(:post, operator_confirmar_passagem_path, autorizacao: @leitura.fetch('autorizacao'))
  expect(page.status_code).to eq(200)
  expect(@acesso.reload.passagem_em).to be_present
end

Então(/^após a passsagem, o saldo do aluno ser R\$ (\d+,\d{2})$/) do |saldo|
  step 'o aluno passa pela catraca'
  expect(@aluno.reload.saldo).to eq(saldo.tr(',', '.').to_d)
end

Então(/^devo efetuar o débito de R\$ (\d+,\d{2})$/) do |valor|
  expect(@acesso.reload.valor_debitado).to eq(valor.tr(',', '.').to_d)
end

Então('não devo efetuar o débito da refeição') do
  expect(@acesso.reload.valor_debitado).to be_zero
  expect(@acesso.passagem_em).to be_nil
end

Então(/^o saldo do aluno deve (?:permanecer em|ser) R\$ (\d+,\d{2})(?: até a passagem)?$/) do |saldo|
  expect(@aluno.reload.saldo).to eq(saldo.tr(',', '.').to_d)
end
# AI: CHATGPT
# PROMPT: Gave all step.rb and .features, asked to remove ambiguities on Cucumber
