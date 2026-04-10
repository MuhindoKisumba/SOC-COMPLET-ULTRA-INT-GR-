import numpy as np
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense

# DATA SIMULÉE
data = np.random.rand(100, 1)

X, y = [], []
for i in range(10, len(data)):
    X.append(data[i-10:i])
    y.append(data[i])

X = np.array(X)
y = np.array(y)

# MODELE
model = Sequential()
model.add(LSTM(50, input_shape=(X.shape[1], 1)))
model.add(Dense(1))

model.compile(optimizer='adam', loss='mse')
model.fit(X, y, epochs=5)

# PRÉDICTION
pred = model.predict(X[-1].reshape(1, 10, 1))
print(" Prediction attaque :", pred)
