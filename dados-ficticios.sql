CREATE DATABASE IF NOT EXISTS parque_estacionamento
  CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE parque_estacionamento;

CREATE TABLE Proprietario (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(120) NOT NULL,
    bi VARCHAR(20) NOT NULL UNIQUE,
    telefone VARCHAR(20),
    email VARCHAR(120)
);

CREATE TABLE Veiculo (
    id INT AUTO_INCREMENT PRIMARY KEY,
    matricula VARCHAR(15) NOT NULL UNIQUE,
    marca VARCHAR(60),
    modelo VARCHAR(60),
    cor VARCHAR(30),
    tipo ENUM('MOTO','LIGEIRO','PESADO') NOT NULL,
    proprietario_id INT NOT NULL,
    FOREIGN KEY (proprietario_id) REFERENCES Proprietario(id)
);

CREATE TABLE Vaga (
    id INT AUTO_INCREMENT PRIMARY KEY,
    numero VARCHAR(10) NOT NULL UNIQUE,
    zona VARCHAR(5),
    tipo_aceite ENUM('MOTO','LIGEIRO','PESADO','TODOS') DEFAULT 'TODOS',
    estado ENUM('LIVRE','OCUPADA','MANUTENCAO') DEFAULT 'LIVRE',
    veiculo_id INT NULL,
    FOREIGN KEY (veiculo_id) REFERENCES Veiculo(id)
);

CREATE TABLE Tarifa (
    id INT AUTO_INCREMENT PRIMARY KEY,
    tipo_veiculo ENUM('MOTO','LIGEIRO','PESADO') NOT NULL,
    valor_primeira_hora DECIMAL(10,2) NOT NULL,
    valor_hora_extra DECIMAL(10,2) NOT NULL
);

CREATE TABLE Bilhete (
    id INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(40) NULL UNIQUE,
    veiculo_id INT NOT NULL,
    vaga_id INT NOT NULL,
    data_hora_entrada DATETIME NOT NULL,
    data_hora_saida DATETIME NULL,
    valor_pago DECIMAL(10,2) NULL,
    estado ENUM('ABERTO','FECHADO') DEFAULT 'ABERTO',
    FOREIGN KEY (veiculo_id) REFERENCES Veiculo(id),
    FOREIGN KEY (vaga_id) REFERENCES Vaga(id)
);

CREATE TABLE FilaEspera (
    id INT AUTO_INCREMENT PRIMARY KEY,
    veiculo_id INT NOT NULL,
    posicao INT NOT NULL,
    chegou_em DATETIME NOT NULL,
    FOREIGN KEY (veiculo_id) REFERENCES Veiculo(id)
);

CREATE TABLE Operacao (
    id INT AUTO_INCREMENT PRIMARY KEY,
    tipo ENUM('ENTRADA','SAIDA','FILA_ENTRADA','FILA_SAIDA','PAGAMENTO') NOT NULL,
    descricao VARCHAR(255),
    matricula VARCHAR(15),
    ocorrido_em DATETIME NOT NULL
);

CREATE TABLE Fatura (
    id INT AUTO_INCREMENT PRIMARY KEY,
    bilhete_id INT NOT NULL UNIQUE,
    numero VARCHAR(30) NOT NULL UNIQUE,
    horas DECIMAL(10,2) NOT NULL,
    preco_hora DECIMAL(10,2) NOT NULL,
    total DECIMAL(10,2) NOT NULL,
    emitida_em DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (bilhete_id) REFERENCES Bilhete(id)
);
```

### Passo 2 — Funções

```sql
DELIMITER //

CREATE FUNCTION vagas_livres() RETURNS INT
READS SQL DATA
BEGIN
    DECLARE total INT;
    SELECT COUNT(*) INTO total FROM Vaga WHERE estado = 'LIVRE';
    RETURN total;
END//

CREATE FUNCTION calcular_valor(p_tipo VARCHAR(10), p_horas DECIMAL(10,2))
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
    RETURN ROUND(p_horas * 100.00, 2);
END//

DELIMITER ;
```

### Passo 3 — Triggers

```sql
DELIMITER //

-- Gera o código único do bilhete, caso não seja fornecido
CREATE TRIGGER trg_gera_codigo_bilhete
BEFORE INSERT ON Bilhete
FOR EACH ROW
BEGIN
    IF NEW.codigo IS NULL THEN
        SET NEW.codigo = CONCAT('BLH-', DATE_FORMAT(NOW(),'%Y%m%d'), '-',
                                UPPER(SUBSTRING(REPLACE(UUID(),'-',''), 1, 8)));
    END IF;
END//

-- Marca a vaga como OCUPADA quando um bilhete é aberto
CREATE TRIGGER trg_bilhete_ocupa_vaga
AFTER INSERT ON Bilhete
FOR EACH ROW
BEGIN
    IF NEW.estado = 'ABERTO' THEN
        UPDATE Vaga SET estado='OCUPADA', veiculo_id=NEW.veiculo_id
        WHERE id = NEW.vaga_id;
    END IF;
END//

-- Liberta a vaga quando o bilhete é fechado
CREATE TRIGGER trg_bilhete_liberta_vaga
AFTER UPDATE ON Bilhete
FOR EACH ROW
BEGIN
    IF OLD.estado='ABERTO' AND NEW.estado='FECHADO' THEN
        UPDATE Vaga SET estado='LIVRE', veiculo_id=NULL
        WHERE id = NEW.vaga_id;
    END IF;
END//

-- Regista a operação de entrada
CREATE TRIGGER trg_op_entrada
AFTER INSERT ON Bilhete
FOR EACH ROW
BEGIN
    INSERT INTO Operacao (tipo, descricao, matricula, ocorrido_em)
    SELECT 'ENTRADA', CONCAT('Entrada na vaga ', v.numero),
           ve.matricula, NEW.data_hora_entrada
    FROM Vaga v, Veiculo ve
    WHERE v.id = NEW.vaga_id AND ve.id = NEW.veiculo_id;
END//

-- Regista a operação de saída
CREATE TRIGGER trg_op_saida
AFTER UPDATE ON Bilhete
FOR EACH ROW
BEGIN
    IF OLD.estado='ABERTO' AND NEW.estado='FECHADO' THEN
        INSERT INTO Operacao (tipo, descricao, matricula, ocorrido_em)
        SELECT 'SAIDA', CONCAT('Saída. Valor pago: ', NEW.valor_pago),
               ve.matricula, NEW.data_hora_saida
        FROM Veiculo ve WHERE ve.id = NEW.veiculo_id;
    END IF;
END//

DELIMITER ;
```

### Passo 4 — Dados iniciais

```sql
INSERT INTO Proprietario (nome, bi, telefone, email) VALUES
('Ana Silva',        '123456789A', '840000001', 'ana.silva@mail.com'),
('Bruno Costa',      '987654321B', '840000002', 'bruno.costa@mail.com'),
('Carla Mendes',     '111222333C', '840000003', 'carla.mendes@mail.com'),
('David Macuácua',   '444555666D', '840000004', 'david.macuacua@mail.com'),
('Elsa Nhampossa',   '777888999E', '840000005', 'elsa.nhampossa@mail.com'),
('Fábio Sitoe',      '222333444F', '840000006', 'fabio.sitoe@mail.com'),
('Gabriela Tembe',   '555666777G', '840000007', 'gabriela.tembe@mail.com'),
('Hélder Cossa',     '888999000H', '840000008', 'helder.cossa@mail.com');

INSERT INTO Veiculo (matricula, marca, modelo, cor, tipo, proprietario_id) VALUES
('AAA-111-MC', 'Toyota',     'Corolla', 'Branco',   'LIGEIRO', 1),
('BBB-222-MC', 'Honda',      'PCX',     'Preto',    'MOTO',    2),
('CCC-333-MC', 'Nissan',     'Navara',  'Cinza',    'LIGEIRO', 3),
('DDD-444-MC', 'Yamaha',     'NMAX',    'Azul',     'MOTO',    4),
('EEE-555-MC', 'Mitsubishi', 'Pajero',  'Vermelho', 'LIGEIRO', 5),
('FFF-666-MC', 'Volvo',      'FH16',    'Branco',   'PESADO',  6),
('GGG-777-MC', 'BMW',        'X5',      'Preto',    'LIGEIRO', 7),
('HHH-888-MC', 'Suzuki',     'Burgman', 'Cinza',    'MOTO',    8);

INSERT INTO Vaga (numero, zona, tipo_aceite) VALUES
('A-01','A','LIGEIRO'),('A-02','A','LIGEIRO'),('A-03','A','LIGEIRO'),
('A-04','A','LIGEIRO'),('A-05','A','LIGEIRO'),
('B-01','B','MOTO'),('B-02','B','MOTO'),('B-03','B','MOTO'),
('B-04','B','MOTO'),('B-05','B','MOTO'),
('C-01','C','PESADO'),('C-02','C','PESADO'),
('C-03','C','PESADO'),('C-04','C','PESADO'),
('D-01','D','TODOS'),('D-02','D','TODOS'),('D-03','D','TODOS'),
('D-04','D','TODOS'),('D-05','D','TODOS');

INSERT INTO Tarifa (tipo_veiculo, valor_primeira_hora, valor_hora_extra) VALUES
('MOTO', 100.00, 100.00),('LIGEIRO', 100.00, 100.00),('PESADO', 100.00, 100.00);

