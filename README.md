# 🎲 Raffle (Lottery) Smart Contract  

[Русский](#-русский) | [English](#-english)  

---

## 🇷🇺 Русский  

### 📌 Описание  
Это смарт-контракт лотереи, развернутый в сети **Sepolia**, который позволяет участникам вносить средства и автоматически выбирает победителя с помощью **Chainlink VRF (Verifiable Random Function)** и **Chainlink Automation**. Контракт написан на **Solidity** и протестирован с помощью **Foundry**.  

**Адрес контракта (Sepolia):**  
[`0xa0833107afbaeb009f41e250c9c8401b7b362bec`](https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec)  

---

## Контракты лотерей с гарантированной случайностью (RU)

### Описание  

Этот код предназначен для создания гарантированной случайностью смарт-контракта для розыгрыша лотереи.  

### Что он делает?  

1. Пользователи имеют возможность участвовать в розыгрыше, оплатив билет. Стоимость билета будет призом, который получит победитель.  
2. Лотерея автоматически и программно выбирает победителя по истечении определенного периода времени.  
3. **Chainlink VRF** генерирует доказательно случайное число.  
4. **Chainlink Automation** регулярно запускает розыгрыш лотереи.  

---

### ⚙️ Как это работает  

1. **Участие** — любой пользователь может войти в лотерею, отправив минимальную сумму ETH.  
2. **Выбор победителя** — контракт либо вызывается через **Chainlink Automation**, либо вручную. Запрашивается случайное число у **Chainlink VRF**.  
3. **Выплата** — победитель получает весь пул ETH, контракт сбрасывается для нового раунда.  

---

### 🛠️ Технологии  
- **Solidity**  
- **Foundry**  
- **Chainlink VRF v2**  
- **Chainlink Automation**  
- **Sepolia Testnet**  

---

### 🚀 Установка и запуск  

```bash
git clone https://github.com/RefreshMyLife/Raffle-Lottery.git
cd raffle-lottery
forge install
forge build
make deploy --network sepolia
```
### 🔍 Тестирование 
forge test

### 📡 Chainlink VRF & Automation
VRF: используется для честного случайного выбора победителя.
Automation: запускает функцию выбора победителя автоматически (или можно вызвать вручную).

Для участия в лотерии необходимо перейти на адресс контракта (https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec#writeContract) и вызвать функцию enterFee() с минимальным значением 0.01
![Contracts UI](./assetc/image/image.png) 

Чтобы работало в автоматическом режиме необходимо зарегистрировать Upkeep в Chainlink Automation, тогда лотерия разыграется автоматически и передаст средства по окончанию раунда (по умолчанию это 30 секунд).
![Chainlink Automation UI](./assetc/image/image-1.png)

Для ручного запуска определения победителя лоттерии, необходимо  найти адрес контракта (https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec#writeContract) и вызвать функцию  performUpkeep() передав 0x
![Contracts UI](./assetc/image/image-2.png)

### 🖥️ Solidity Примеры

Вход в лотерею:
```solidity
function enterRaffle() public payable {
    if (msg.value < I_ENTRANCE_FEE) {
        revert Raffle__SendMoreToEnterRaffle();
    }
    if (raffleState != RaffleState.OPEN) {
        revert Raffle__RaffleNotOpen();
    }
    players.push(payable(msg.sender));
    emit RaffleEnter(msg.sender);
}
```
**Вход в лотерею:**
```solidity
function enterRaffle() public payable {
    if (msg.value < I_ENTRANCE_FEE) {
        revert Raffle__SendMoreToEnterRaffle();
    }
    if (raffleState != RaffleState.OPEN) {
        revert Raffle__RaffleNotOpen();
    }
    players.push(payable(msg.sender));
    emit RaffleEnter(msg.sender);
}
```

**Автоматический выбор победителя (Chainlink Automation / performUpkeep):**
```solidity
function performUpkeep(bytes calldata /* performData */) external override {
    (bool upkeepNeeded, ) = checkUpkeep("");
    if (!upkeepNeeded) {
        revert Raffle__UpkeepNotNeeded(
            address(this).balance,
            players.length,
            uint256(raffleState)
        );
    }

    raffleState = RaffleState.CALCULATING;
    uint256 requestId = s_vrfCoordinator.requestRandomWords(
        VRFV2PlusClient.RandomWordsRequest({
            keyHash: I_GAS_LANE,
            subId: I_SUBSCRIPTION_ID,
            requestConfirmations: REQUEST_CONFIRMATIONS,
            callbackGasLimit: I_CALLBACK_GAS_LIMIT,
            numWords: NUM_WORDS,
            extraArgs: VRFV2PlusClient._argsToBytes(
                VRFV2PlusClient.ExtraArgsV1({nativePayment: false})
            )
        })
    );
    emit RequestedRaffleWinner(requestId);
}
```

**Получение случайного числа и определение победителя:**
```solidity
function fulfillRandomWords(
      uint256,
      /* requestId */ uint256[] calldata randomWords
  ) internal override {
      uint256 indexOfWinner = randomWords[0] % players.length;
      address payable winner = players[indexOfWinner];
      recentWinner = winner;
      players = new address payable[](0);
      raffleState = RaffleState.OPEN;
      lastTimeStamp = block.timestamp;
      emit WinnerPicked(winner);
      (bool success, ) = winner.call{value: address(this).balance}("");
      if (!success) {
          revert Raffle__TransferFailed();
      }
  }
```

### 🧪 Тесты и покрытие  

Все ключевые функции Raffle.sol покрыты unit-тестами.  

- ✅ Количество тестов: 28  
- 📈 Coverage: 87.93%% (lines), 92.16% (statements), 75.00% (branches), 78.57% (funcs)


## 🇬🇧 English  

### 📌 Description  
This is a lottery smart contract deployed on the **Sepolia** testnet. It allows participants to enter by sending ETH and automatically selects a winner using **Chainlink VRF (Verifiable Random Function)** and **Chainlink Automation**. The contract is written in **Solidity** and tested with **Foundry**.  

**Contract Address (Sepolia):**  
[`0xa0833107afbaeb009f41e250c9c8401b7b362bec`](https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec)  

---

## Proveably Random Raffle Contracts (EN)

### About  

This code implements a provably random lottery smart contract.  

### What it does  

1. Users can participate in the raffle by purchasing a ticket. Ticket fees accumulate and are awarded to the winner.  
2. The lottery automatically and programmatically picks a winner after a set time interval.  
3. **Chainlink VRF** generates a provably random number.  
4. **Chainlink Automation** triggers the lottery draw at regular intervals.  

---

### ⚙️ How It Works  

1. **Entry** — any user can join the raffle by sending at least the minimum entrance fee.  
2. **Winner Selection** — the contract is triggered either by **Chainlink Automation** or manually. It then requests randomness from **Chainlink VRF**.  
3. **Payout** — the winner receives the entire ETH pool, and the contract resets for the next round.  

---

### 🛠️ Tech Stack  
- **Solidity**  
- **Foundry**  
- **Chainlink VRF v2**  
- **Chainlink Automation**  
- **Sepolia Testnet**  

---

### 🚀 Setup & Deployment  

```bash
git clone https://github.com/RefreshMyLife/Raffle-Lottery.git
cd raffle-lottery
forge install
forge build
make deploy --network sepolia
```
### 🔍 Тестирование 
forge test

### 📡 Chainlink VRF & Automation
- **VRF**: used to fairly and verifiably select the raffle winner.
- **Automation**: automatically calls the winner selection function (can also be triggered manually).

To participate in the raffle, go to the contract on Etherscan: https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec#writeContract 
Call the **enterRaffle()**function with at least **0.01 ETH**.
![Contracts UI](./assetc/image/image.png) 

For automatic mode, register an Upkeep on Chainlink Automation. The raffle will then draw automatically and transfer funds to the winner at the end of each round (default interval: 30 seconds).
![Chainlink Automation UI](./assetc/image/image-1.png)

For manual mode, open the contract on Etherscan and call the **performUpkeep()** function with 0x as input. (https://sepolia.etherscan.io/address/0xa0833107afbaeb009f41e250c9c8401b7b362bec#writeContract) и вызвать функцию  performUpkeep() передав 0x
![Contracts UI](./assetc/image/image-2.png)

### 🖥️ Solidity Examples

**Entering the raffle:**
```solidity
function enterRaffle() public payable {
    if (msg.value < I_ENTRANCE_FEE) {
        revert Raffle__SendMoreToEnterRaffle();
    }
    if (raffleState != RaffleState.OPEN) {
        revert Raffle__RaffleNotOpen();
    }
    players.push(payable(msg.sender));
    emit RaffleEnter(msg.sender);
}
```

**Automatic winner selection (Chainlink Automation / performUpkeep):**
```solidity
function performUpkeep(bytes calldata /* performData */) external override {
    (bool upkeepNeeded, ) = checkUpkeep("");
    if (!upkeepNeeded) {
        revert Raffle__UpkeepNotNeeded(
            address(this).balance,
            players.length,
            uint256(raffleState)
        );
    }

    raffleState = RaffleState.CALCULATING;
    uint256 requestId = s_vrfCoordinator.requestRandomWords(
        VRFV2PlusClient.RandomWordsRequest({
            keyHash: I_GAS_LANE,
            subId: I_SUBSCRIPTION_ID,
            requestConfirmations: REQUEST_CONFIRMATIONS,
            callbackGasLimit: I_CALLBACK_GAS_LIMIT,
            numWords: NUM_WORDS,
            extraArgs: VRFV2PlusClient._argsToBytes(
                VRFV2PlusClient.ExtraArgsV1({nativePayment: false})
            )
        })
    );
    emit RequestedRaffleWinner(requestId);
}
```

**Fulfilling randomness and selecting the winner:**
```solidity
function fulfillRandomWords(
      uint256,
      /* requestId */ uint256[] calldata randomWords
  ) internal override {
      uint256 indexOfWinner = randomWords[0] % players.length;
      address payable winner = players[indexOfWinner];
      recentWinner = winner;
      players = new address payable[](0);
      raffleState = RaffleState.OPEN;
      lastTimeStamp = block.timestamp;
      emit WinnerPicked(winner);
      (bool success, ) = winner.call{value: address(this).balance}("");
      if (!success) {
          revert Raffle__TransferFailed();
      }
  }
```

### 🧪 Tests & Coverage  

All core functions in Raffle.sol are covered with unit tests. 

- ✅ Number of tests: 28
- 📈 Coverage: 87.93% (lines), 92.16% (statements), 75.00% (branches), 78.57% (functions)
