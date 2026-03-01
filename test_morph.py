from typing import Union

def calculate_sum(a: Union[int, float], b: Union[int, float]) -> Union[int, float]:
    """Add two numbers and return the result."""
    return a + b

def multiply_two_numbers(x: Union[int, float], y: Union[int, float]) -> Union[int, float]:
    """Multiply two numbers."""
    return x * y

class Calculator:
    def __init__(self):
        self.history = []

    def add(self, a, b):
        if not isinstance(a, (int, float)) or not isinstance(b, (int, float)):
            raise TypeError("Inputs must be numeric")
        result = a + b
        self.history.append(f"add({a}, {b}) = {result}")
        return result

    def multiply(self, x, y):
        result = x * y
        self.history.append(f"multiply({x}, {y}) = {result}")
        return result

if __name__ == "__main__":
    calc = Calculator()
    print(calc.add(5, 3))
    print(calc.multiply(4, 7))
