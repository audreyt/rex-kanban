# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law closes_mutual_wait:
  {K.trace(K.Fork{2n,K.Leaf{1n,K.Needs{2n}},K.Leaf{2n,K.Needs{1n}}},1n)
    == K.Cycle{1n,[2n,1n]} : K.Trail}

law names_missing_key:
  {K.trace(K.Leaf{1n,K.Needs{7n}},1n) == K.Missing{7n,[1n]} : K.Trail}

law path_to_action:
  {K.trace(K.Fork{2n,K.Leaf{1n,K.Needs{2n}},K.Fork{3n,K.Leaf{2n,K.Needs{3n}},K.Leaf{3n,K.Free{}}}},1n)
    == K.Action{3n,[2n,1n]} : K.Trail}
