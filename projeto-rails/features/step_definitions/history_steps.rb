module PassosHistoricoEstudante
  def horario_do_lancamento(data)
    Time.find_zone!('America/Sao_Paulo').strptime("#{data} 12:00", '%d/%m/%Y %H:%M')
  end
end

World(PassosHistoricoEstudante)

Dado('que existem as seguintes recargas registradas:') do |tabela|
  tabela.hashes.each do |linha|
    usuario_aceitacao(linha.fetch('identificação')).recargas.create!(
      data_hora: horario_do_lancamento(linha.fetch('data')), valor: linha.fetch('valor').tr(',', '.').to_d,
      metodo: 'pix', status: 'concluida'
    )
  end
end

Dado('que existem as seguintes refeições registradas:') do |tabela|
  tabela.hashes.each do |linha|
    aluno = usuario_aceitacao(linha.fetch('identificação'))
    horario = horario_do_lancamento(linha.fetch('data'))
    valor = linha.fetch('valor').tr(',', '.').to_d
    turno = Turno.find_or_create_by!(nome: linha.fetch('refeição')) do |novo|
      novo.assign_attributes(inicio: '17:00', fim: '20:00', preco: valor)
    end
    aluno.acessos.create!(turno: turno, catraca: catraca_aceitacao('04'), data_hora: horario,
                          passagem_em: horario, status: 'liberado', valor_debitado: valor)
  end
end

Dado('que estou autenticado como estudante com identificação {string}') do |matricula|
  entrar_aceitacao(matricula)
end

Dado('que não estou autenticado') do
  Capybara.reset_sessions!
end

Quando(/^(?:consulto meu extrato de recargas(?: e histórico de refeições)?|consulto meu histórico de refeições|tento consultar o extrato de recargas e histórico de refeições)$/) do
  visit student_extrato_refeicoes_path(periodo: 'todos')
end

Então('devo ver somente {int} recargas') do |quantidade|
  linhas = all('.statement-table .statement-credit-row', count: quantidade)
  recibos = linhas.map { |linha| URI.parse(linha.find_link('Ver recibo')[:href]).path }
  esperados = @usuario_aceitacao.recargas.concluida.map do |recarga|
    student_recibo_extrato_refeicoes_path(tipo: 'recarga', id: recarga.id)
  end
  expect(recibos).to match_array(esperados)
end

Então('devo ver somente as seguintes refeições:') do |tabela|
  linhas = all('.statement-table tbody tr:not(.statement-credit-row)', count: tabela.hashes.size)
  refeicoes = linhas.map do |linha|
    data = linha.find('.statement-date strong').text.split(',').first
    [data, linha.find('.statement-event').text, linha.find('.statement-amount').text]
  end
  esperadas = tabela.hashes.map do |linha|
    [linha.fetch('data'), linha.fetch('refeição'), "− R$ #{linha.fetch('valor')}"]
  end
  expect(refeicoes).to match_array(esperadas)
end

Então('devo ser informado de que não tenho recargas registradas') do
  expect(page).to have_text('0 recargas concluídas')
  expect(page).to have_css('.statement-empty', text: 'Nenhum lançamento encontrado')
end

Então('devo ser informado de que não tenho refeições registradas') do
  expect(page).to have_css('.statement-metric strong', text: /\A0 refeições\z/)
  expect(page).to have_css('.statement-empty', text: 'Nenhum lançamento encontrado')
end

Então('devo ser informado de que preciso me autenticar') do
  expect(page).to have_current_path(login_path)
  expect(page).to have_text('Acesso restrito a estudantes.')
end

Então('não devo ver nenhum dado de recargas ou refeições') do
  expect(page).to have_no_css('.statement-table, .statement-metrics')
  expect(page).to have_no_link('Ver recibo')
end
# AI: CHATGPT
# PROMPT: Gave all step.rb and .features, asked to remove ambiguities on Cucumber
