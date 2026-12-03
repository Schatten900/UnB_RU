module ConsultaRelatorioGlobal
  def consultar_acessos_globais
    @acessos_globais = Acesso.relatorio_global(ator: @usuario_aceitacao, **@filtros_globais).to_a
  rescue Acesso::PermissaoNegada => erro
    @erro_relatorio = erro
    @acessos_globais = nil
  end
end

World(ConsultaRelatorioGlobal)

Dado("que existem os seguintes acessos registrados:") do |tabela|
  estudante = usuario_aceitacao("221012345")
  tabela.hashes.each do |linha|
    restaurante = Restaurante.find_or_create_by!(nome: linha.fetch("restaurante"))
    catraca = restaurante.catracas.find_or_create_by!(id: Integer(linha.fetch("catraca"))) do |nova|
      nova.assign_attributes(piso: 1, modo_acesso: "normal")
    end
    horario = Time.current
    estudante.acessos.create!(catraca: catraca, turno: turno_aceitacao, status: "liberado",
                              data_hora: horario, passagem_em: horario, valor_debitado: turno_aceitacao.preco)
  end
end

Quando(/^consulto o relatório global de acessos(?: sem filtros)?$/) do
  @filtros_globais = {}
  consultar_acessos_globais
end

Quando(/^filtro pelo restaurante (.+)$/) do |nome|
  @filtros_globais[:restaurante_id] = Restaurante.find_by!(nome: nome).id
  consultar_acessos_globais
end

Quando("filtro pela catraca {int}") do |numero|
  @filtros_globais[:catraca_id] = numero
  consultar_acessos_globais
end

Então("devo ver {int} acesso(s)") do |quantidade|
  expect(@acessos_globais.size).to eq(quantidade)
end

Então("não devo ver nenhum acesso") do
  expect(@acessos_globais).to be_empty
end

Então("devo ser informado de que não tenho permissão") do
  expect(@erro_relatorio).to be_a(Acesso::PermissaoNegada)
  expect(@erro_relatorio.message).to include("não tem permissão")
end

Então("não devo ver nenhum resultado") do
  expect(@acessos_globais).to be_nil
end
