require 'rails_helper'

RSpec.describe 'Relatório global de operações', type: :request do
  let(:admin) { Usuario.create!(matricula: '999900001', nome: 'Admin', senha: 'senha') }
  let(:estudante) { Usuario.create!(matricula: '221012345', nome: 'Aluno', senha: 'senha', saldo: 20) }

  def entrar(usuario)
    post login_path, params: { matricula: usuario.matricula, senha: 'senha' }
  end

  def texto(elemento)
    elemento.text.gsub(/\s+/, ' ').strip
  end

  it 'exige autenticação e nega a consulta ao estudante' do
    get admin_relatorio_global_path
    expect(response).to have_http_status(:unauthorized)

    entrar(estudante)
    get admin_relatorio_global_path
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq('Acesso restrito a administradores.')
  end

  it 'exibe o relatório vazio sem divisão por zero' do
    entrar(admin)
    get admin_relatorio_global_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Nenhum acesso registrado', 'Nenhum restaurante cadastrado.',
                                     'Nenhum turno cadastrado.')
    pagina = Nokogiri::HTML(response.body)
    totais = pagina.css('tfoot td').map { |celula| texto(celula) }
    expect(totais).to eq(['Total Consolidado', '0', '0', '0', 'R$ 0,00'])
  end

  it 'consolida apenas passagens confirmadas por restaurante, turno e modalidade' do
    darcy = Restaurante.create!(nome: 'RU Darcy')
    gama = Restaurante.create!(nome: 'RU Gama')
    catraca_darcy = darcy.catracas.create!(piso: 1, modo_acesso: 'fastpass')
    catraca_gama = gama.catracas.create!(piso: 1, modo_acesso: 'normal')
    almoco = Turno.create!(nome: 'Almoço', inicio: '11:00', fim: '14:00', preco: 4.5)
    jantar = Turno.create!(nome: 'Jantar', inicio: '17:00', fim: '20:00', preco: 7.5)
    janela = almoco.time_frames.create!(inicio: '12:00', fim: '12:15')
    inscricao = InscricaoFastpass.create!(usuario: estudante, catraca: catraca_darcy, time_frame: janela,
                                          sorteio: Sorteio.create!(data: Date.current, status: 'concluido'), resultado: 'ganhou')
    Acesso.create!(usuario: estudante, turno: almoco, catraca: catraca_darcy,
                   inscricao_fastpass: inscricao, data_hora: Time.current, passagem_em: Time.current,
                   status: 'liberado', valor_debitado: 4.5)
    Acesso.create!(usuario: estudante, turno: jantar, catraca: catraca_gama,
                   data_hora: Time.current, passagem_em: Time.current, status: 'liberado', valor_debitado: 7.5)
    %w[pendente bloqueado].each do |status|
      Acesso.create!(usuario: estudante, turno: almoco, catraca: catraca_darcy,
                     data_hora: Time.current, status: status, valor_debitado: 0)
    end
    Recarga.create!(usuario: estudante, valor: 100, metodo: 'pix', status: 'concluida', data_hora: Time.current)

    entrar(admin)
    get admin_relatorio_global_path

    expect(response).to have_http_status(:ok)
    pagina = Nokogiri::HTML(response.body)
    expect(pagina.css('tfoot td').map { |celula| texto(celula) }).to eq(
      ['Total Consolidado', '2', '1', '1', 'R$ 12,00']
    )
    linhas = pagina.css('tbody tr').map { |linha| linha.css('td').map { |celula| texto(celula) } }
    expect(linhas).to include(['RU Darcy Campus Darcy Ribeiro', '1', '1', '0', 'R$ 4,50'],
                              ['RU Gama Campus Darcy Ribeiro', '1', '0', '1', 'R$ 7,50'])
    expect(texto(pagina)).to include('Ticket médio por refeição: R$ 6,00')
  end
end
