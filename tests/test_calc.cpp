#include <gtest/gtest.h>

#include "calc.h"

TEST(CalcTest, BasicAddition) {
    EXPECT_EQ(add(2, 3), 5);
    EXPECT_EQ(add(-1, 1), 0);
}
