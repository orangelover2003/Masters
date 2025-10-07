import streamlit as st
import numpy as np
import pandas as pd

st.title("Hello from iPad + Codespaces")
st.write("If you see this, your Python environment is alive.")
data = pd.DataFrame(np.random.randn(50, 3), columns=list("ABC"))
st.line_chart(data)
